// The first matching upper bound sets the fill color, including while charging.
const BATTERY_LEVELS = [
  { max: 20, color: "#f43f5e" }, // Low, rose
  { max: 80, color: "#fb923c" }, // Medium, orange
  { max: 100, color: "#10b981" }, // High, green
];

const BATTERY_STATES = {
  charging: { title: "Charging", estimate: "until full" },
  onBattery: { title: "On battery", estimate: "remaining" },
  charged: { title: "Fully charged" },
  dischargingOnAC: { title: "Discharging while plugged in", estimate: "remaining" },
  pluggedIn: { title: "Plugged in, not charging" },
  unavailable: { title: "Battery unavailable", placeholder: "—" },
};

function batteryState(reading) {
  if (!reading) return BATTERY_STATES.unavailable;
  if (reading.charging) return BATTERY_STATES.charging;
  if (reading.power_source === "battery") return BATTERY_STATES.onBattery;
  if (reading.state === "charged") return BATTERY_STATES.charged;
  if (reading.state === "discharging") return BATTERY_STATES.dischargingOnAC;
  return BATTERY_STATES.pluggedIn;
}

function tooltip(state, minutes) {
  if (!state.estimate || !Number.isInteger(minutes) || minutes <= 0) return state.title;
  const hours = Math.floor(minutes / 60);
  const remainder = minutes % 60;
  const duration = [hours && `${hours}h`, remainder && `${remainder}m`].filter(Boolean).join(" ");
  return `${state.title} · ${duration} ${state.estimate}`;
}

// Read the M1 battery while the dashboard is visible.
export function initialize(api, mountWidget) {
  let indicator;
  let reading = null;
  let pending = false;

  function mount(controls) {
    indicator = document.createElement("span");
    indicator.dataset.homelabBattery = "";
    indicator.className = "shrink-0 flex items-center justify-center service-tag";
    indicator.tabIndex = 0;
    indicator.setAttribute("role", "img");
    const content = document.createElement("span");
    content.className = "flex items-center gap-1 p-4 text-xs rounded-b-[3px] " +
      "hover:bg-theme-500/10 dark:hover:bg-theme-900/20";
    const icon = document.createElement("span");
    icon.className = "homelab-battery-icon";
    icon.setAttribute("aria-hidden", "true");
    const percent = document.createElement("span");
    percent.dataset.batteryPercent = "";
    percent.setAttribute("aria-hidden", "true");
    content.append(percent, icon);
    indicator.append(content);
    controls.append(indicator);
    render();
    return indicator;
  }

  function render() {
    if (!indicator?.isConnected) return;
    // Clear old percentages after a failed read or a suspended browser tab.
    const fresh = reading && Date.now() - reading.sampled_at * 1000 <= 90000;
    const sample = fresh ? reading : null;
    const state = batteryState(sample);
    const title = tooltip(state, sample?.remaining_minutes);
    const display = sample ? `${sample.percent}%` : state.placeholder;
    const level = sample && BATTERY_LEVELS.find(({ max }) => sample.percent <= max);

    const icon = indicator.querySelector(".homelab-battery-icon");
    icon.toggleAttribute("data-charging", state === BATTERY_STATES.charging);
    icon.style.setProperty("--charge", sample ? `${sample.percent}%` : "0%");
    icon.style.color = level?.color ?? "";
    indicator.toggleAttribute("data-unavailable", !sample);
    indicator.title = title;
    indicator.setAttribute("aria-label", sample ? `Battery ${sample.percent}%, ${title}` : title);
    const value = indicator.querySelector("[data-battery-percent]");
    if (value.textContent !== display) value.textContent = display;
  }

  async function refresh() {
    render();
    if (pending || document.hidden) return;
    pending = true;
    try {
      const response = await fetch(new URL("battery", api), {
        mode: "cors",
        credentials: "omit",
        redirect: "error",
        cache: "no-store",
        signal: AbortSignal.timeout(5000),
      });
      if (!response.ok) throw new Error(BATTERY_STATES.unavailable.title);
      const result = await response.json();
      if (
        !Number.isInteger(result.percent) || result.percent < 0 || result.percent > 100 ||
        typeof result.charging !== "boolean" || typeof result.state !== "string" ||
        !["AC", "battery"].includes(result.power_source) ||
        !Number.isFinite(result.sampled_at) || result.sampled_at * 1000 > Date.now() + 5000
      ) {
        throw new Error("Invalid battery reading");
      }
      reading = result;
    } catch {
      reading = null;
    } finally {
      pending = false;
      render();
    }
  }

  mountWidget("homelab", mount);
  document.addEventListener("visibilitychange", refresh);
  setInterval(refresh, 30000);
  refresh();
}
