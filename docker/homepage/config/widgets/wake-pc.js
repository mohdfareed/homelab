// Shared by the power button tooltip, accessible label and live status.
const WAKE_MESSAGES = {
  idle: "Wake PC",
  sending: "Sending wake request…",
  sent: "Wake sent",
  denied: "Wake denied: check Tailscale access.",
  cooldown: "Wait a moment, then retry.",
  serverError: "Wake failed: check helper log.",
  httpError: (status) => `Wake failed (${status}).`,
  timeout: "Wake request timed out. Retry if needed.",
  networkError: "Wake request failed. Check connection and retry.",
};

function responseMessage(response) {
  if (response.ok) return WAKE_MESSAGES.sent;
  if (response.status === 403) return WAKE_MESSAGES.denied;
  if (response.status === 429) return WAKE_MESSAGES.cooldown;
  if (response.status >= 500) return WAKE_MESSAGES.serverError;
  return WAKE_MESSAGES.httpError(response.status);
}

// Wake requests are explicit user actions. Preserve the in-flight state across rerenders.
export function initialize(api, mountWidget) {
  let busy = false;
  let message = "";
  let errorTimer;

  function updateStatus() {
    const button = document.querySelector("[data-wake-pc]");
    const status = document.querySelector("[data-wake-status]");
    if (!button || !status) return;
    button.disabled = busy;
    button.title = message || WAKE_MESSAGES.idle;
    button.setAttribute("aria-label", button.title);
    if (status.textContent !== message) status.textContent = message;
  }

  function mount(controls) {
    const button = document.createElement("button");
    button.type = "button";
    button.className = "shrink-0 flex items-center justify-center cursor-pointer service-tag";
    button.dataset.wakePc = "";

    const indicator = document.createElement("span");
    indicator.className = "w-auto text-center overflow-hidden p-4 rounded-b-[3px] " +
      "hover:bg-theme-500/10 dark:hover:bg-theme-900/20";
    const icon = document.createElement("span");
    icon.className = "block h-3 w-3 bg-emerald-500 wake-pc-icon";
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
      if (busy) return;

      clearTimeout(errorTimer);
      busy = true;
      message = WAKE_MESSAGES.sending;
      updateStatus();
      let retryAfter = 0;
      let sent = false;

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
        sent = response.ok;
        message = responseMessage(response);
      } catch (error) {
        message = error.name === "TimeoutError" ? WAKE_MESSAGES.timeout : WAKE_MESSAGES.networkError;
      } finally {
        // Error feedback lasts five seconds independently of the server cooldown.
        if (!sent) {
          errorTimer = setTimeout(() => {
            message = "";
            updateStatus();
          }, 5000);
        }
        updateStatus();
        if (retryAfter > 0) await new Promise((resolve) => setTimeout(resolve, retryAfter * 1000));
        if (sent) message = "";
        busy = false;
        updateStatus();
      }
    });
    controls.append(status, button);
    updateStatus();
    return button;
  }

  mountWidget("pc", mount);
}
