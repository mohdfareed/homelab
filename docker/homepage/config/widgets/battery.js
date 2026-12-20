// Read the M1 battery while the dashboard is visible.
export function initialize(api, mountWidget) {
  let indicator;
  let reading = null;
  let unavailable = false;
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
    icon.className = "block h-3 w-3 homelab-battery-icon";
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
    const valid = fresh && !unavailable;
    const percent = valid ? `${reading.percent}%` : "—";
    const title = !valid
      ? "Battery unavailable"
      : reading.charging
      ? "Charging"
      : reading.power_source === "battery"
      ? "On battery"
      : reading.state === "charged"
      ? "Fully charged"
      : reading.state === "discharging"
      ? "Discharging while plugged in"
      : "Plugged in, not charging";
    const label = `Battery ${percent}: ${title}`;
    const icon = indicator.querySelector(".homelab-battery-icon");
    indicator.dataset.level = !valid
      ? ""
      : reading.percent <= 20
      ? "low"
      : reading.percent <= 80
      ? "medium"
      : "high";
    icon.style.setProperty("--charge", valid ? percent : "0%");
    indicator.dataset.state = valid ? (reading.charging ? "charging" : "ready") : "unavailable";
    indicator.title = title;
    indicator.setAttribute("aria-label", label);
    const display = valid && reading.charging ? "⚡ " + percent : percent;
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
      if (!response.ok) throw new Error("Battery unavailable");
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
      unavailable = false;
    } catch {
      unavailable = true;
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
