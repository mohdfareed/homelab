// Shared by the power button tooltip, accessible label and live status.
const WAKE_MESSAGES = {
  sending: "Sending wake request…",
  sent: "Waiting for PC to come online…",
  denied: "Wake denied: check Tailscale access.",
  cooldown: "Wait a moment, then retry.",
  serverError: "Wake failed: check helper log.",
  httpError: (status) => `Wake failed (${status}).`,
  timeout: "Wake request timed out. Retry if needed.",
  networkError: "Wake request failed. Check connection and retry.",
};

function responseMessage(response) {
  if (response.status === 403) return WAKE_MESSAGES.denied;
  if (response.status === 429) return WAKE_MESSAGES.cooldown;
  if (response.status >= 500) return WAKE_MESSAGES.serverError;
  return WAKE_MESSAGES.httpError(response.status);
}

// Wake requests are explicit user actions. Preserve the in-flight state across rerenders.
export function initialize(api, mountWidget) {
  let sending = false;
  let wakeTimer;
  let coolingDown = false;
  let message = "";
  let errorTimer;
  let lastSeen = NaN;
  let pending = false;

  // Use the same Homepage proxy as the Machines → PC card.
  async function refresh() {
    if (pending || document.hidden) return;
    pending = true;

    try {
      const url = "/api/services/proxy?group=Machines&service=PC&index=0&endpoint=device";
      const response = await fetch(url, { cache: "no-store", signal: AbortSignal.timeout(5000) });
      const device = response.ok ? await response.json() : null;

      lastSeen =
        !device?.error && !device?.message && typeof device?.lastSeen === "string" ? Date.parse(device.lastSeen) : NaN;
    } catch {
      lastSeen = NaN;
    } finally {
      pending = false;
      updateStatus();
    }
  }

  function updateStatus() {
    const age = Date.now() - lastSeen;
    const online = age >= -5000 && age <= 60000;
    if (online && wakeTimer) {
      clearTimeout(wakeTimer);
      wakeTimer = undefined;
    }

    const button = document.querySelector("[data-wake-pc]");
    const status = document.querySelector("[data-wake-status]");
    if (!button || !status) return;

    button.disabled = sending || Boolean(wakeTimer) || coolingDown;
    let label = "Wake PC — Status unavailable";
    let color = "bg-yellow-500";
    if (sending || wakeTimer) {
      label = sending ? WAKE_MESSAGES.sending : WAKE_MESSAGES.sent;
      color = "bg-blue-500";
    } else if (online) {
      label = "Wake PC — Seen within the last minute";
      color = "bg-emerald-500";
    } else if (age > 60000) {
      label = "Wake PC — Last seen over a minute ago";
      color = "bg-red-500";
    }

    button.querySelector(".wake-pc-icon").className = `block h-3 w-3 wake-pc-icon ${color}`;
    button.title = message || label;
    button.setAttribute("aria-label", button.title);
    if (status.textContent !== button.title) status.textContent = button.title;
  }

  function mount(controls) {
    const button = document.createElement("button");
    button.type = "button";
    button.className = "shrink-0 flex items-center justify-center cursor-pointer service-tag";
    button.dataset.wakePc = "";

    const indicator = document.createElement("span");
    indicator.className =
      "w-auto text-center overflow-hidden p-4 rounded-b-[3px] " + "hover:bg-theme-500/10 dark:hover:bg-theme-900/20";
    const icon = document.createElement("span");
    icon.className = "wake-pc-icon";
    icon.setAttribute("aria-hidden", "true");
    indicator.append(icon);
    button.append(indicator);

    const status = document.createElement("span");
    status.className = "sr-only";
    status.dataset.wakeStatus = "";
    status.setAttribute("role", "status");
    status.setAttribute("aria-live", "polite");

    // Keep one request in flight, including when Homepage replaces the card.
    button.addEventListener("click", async (event) => {
      event.preventDefault();
      event.stopPropagation();
      if (button.disabled) return;

      clearTimeout(errorTimer);
      sending = true;
      message = "";
      updateStatus();
      let retryAfter = 0;

      try {
        const response = await fetch(new URL("wake-pc", api), {
          method: "POST",
          headers: { "X-Wake-PC": "1" },
          mode: "cors",
          credentials: "omit",
          redirect: "error",
          signal: AbortSignal.timeout(10000),
        });
        retryAfter = Number(response.headers.get("Retry-After"));
        if (response.ok) {
          wakeTimer = setTimeout(() => {
            wakeTimer = undefined;
            updateStatus();
            refresh();
          }, 60000);
        } else {
          message = responseMessage(response);
        }
      } catch (error) {
        message = error.name === "TimeoutError" ? WAKE_MESSAGES.timeout : WAKE_MESSAGES.networkError;
      }

      sending = false;
      if (message) {
        errorTimer = setTimeout(() => {
          message = "";
          updateStatus();
        }, 5000);
      }

      if (retryAfter > 0) {
        coolingDown = true;
        setTimeout(() => {
          coolingDown = false;
          updateStatus();
        }, retryAfter * 1000);
      }
      updateStatus();
    });
    controls.append(status, button);
    updateStatus();
    return button;
  }

  mountWidget("pc", mount);
  document.addEventListener("visibilitychange", refresh);
  setInterval(refresh, 15000);
  refresh();
}
