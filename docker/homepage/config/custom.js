// Homepage loads this script on the dashboard. Each widget owns its own state.
(() => {
  if (window.homelabWidgets) return;
  window.homelabWidgets = true;

  const style = document.createElement("link");
  style.rel = "stylesheet";
  style.href = "/homelab/custom.css";
  document.head.append(style);

  const host = location.hostname.replace(/^dashboard\./, "homelab.");
  const api = new URL("/api/", `https://${host}`);

  // Homepage replaces service cards during navigation. Only remount when a
  // widget is detached, leaving ordinary dashboard updates alone.
  function mountWidget(id, mount) {
    let widget;
    function attach() {
      if (widget?.isConnected) return;
      const controls = document.querySelector(`#${id} .service-title .service-tags`);
      if (controls) widget = mount(controls);
    }
    const root = document.getElementById("__next") || document.body;
    new MutationObserver(attach).observe(root, { childList: true, subtree: true });
    attach();
  }

  for (const name of ["battery", "wake-pc"]) {
    import(`/homelab/widgets/${name}.js`)
      .then(({ initialize }) => initialize(api, mountWidget))
      .catch((error) => console.error(`Failed to load ${name}`, error));
  }
})();
