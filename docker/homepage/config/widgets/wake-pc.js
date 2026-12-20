// Wake requests are explicit user actions. Preserve the in-flight state across rerenders.
export function initialize(api, mountWidget) {
  let busy = false;
  let message = "";

  function updateStatus() {
    const button = document.querySelector("[data-wake-pc]");
    const status = document.querySelector("[data-wake-status]");
    if (!button || !status) return;
    button.disabled = busy;
    button.title = message || "Wake PC";
    button.setAttribute("aria-label", button.title);
    if (status.textContent !== message) status.textContent = message;
  }

  function mount(controls) {
    const button = document.createElement("button");
    button.type = "button";
    button.className = "shrink-0 flex items-center justify-center cursor-pointer service-tag";
    button.dataset.wakePc = "";
    button.title = "Wake PC";
    button.setAttribute("aria-label", "Wake PC");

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

      busy = true;
      message = "Sending wake request…";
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
        if (response.ok) message = "Wake sent";
        else if (response.status === 403) message = "Wake denied: check Tailscale access.";
        else if (response.status === 429) message = "Wait a moment, then retry.";
        else if (response.status >= 500) message = "Wake failed: check helper log.";
        else message = `Wake failed (${response.status}).`;
      } catch (error) {
        message = error.name === "TimeoutError"
          ? "Wake request timed out. Retry if needed."
          : "Wake request failed. Check connection and retry.";
      } finally {
        updateStatus();
        if (retryAfter > 0) await new Promise((resolve) => setTimeout(resolve, retryAfter * 1000));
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
