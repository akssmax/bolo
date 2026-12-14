/* Site configuration: the one place to edit links before launch.
   Download buttons link to /download, which public/_redirects sends to the latest GitHub
   release's Bolo.dmg. Set downloadUrl only to override that (for example a mirror).
   The HTML also carries the GitHub URL as a no-JS fallback (GITHUB in scripts/build-pages.py
   and the links in src/pages); keep them in step if the repository ever moves. */
window.BOLO_CONFIG = {
  githubUrl: "https://github.com/akssmax/bolo",
  downloadUrl: null,
  // TODO(launch): confirm with the release build. Shown next to every download button.
  dmgSize: "~18 MB"
};
