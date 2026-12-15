/* Home page: WebGL hero field, demos, and the stage tilt that settles flat on scroll. */
import { initTalk } from "./talk.js?v=202612151041";
import { initPlayground, initStyles, initHinglish, initNet, initModels } from "./demos.js?v=202612151041";
import { initFeatures } from "./features.js?v=202612151041";
import { initGL } from "./gl.js?v=202612151041";
import { motion } from "./util.js?v=202612151041";

function initStage() {
  const M = motion();
  const stage = document.querySelector("[data-stage]");
  const win = stage && stage.querySelector(".talk-window");
  if (!M || !win) return;
  // Tilted back and slightly small at first; flat by the time it reaches the upper third.
  M.scroll(M.animate(win, { rotateX: [16, 0], scale: [0.92, 1], y: [24, 0] }, { ease: "linear" }),
    { target: stage, offset: ["start end", "start 0.3"] });
}

for (const init of [initGL, initTalk, initStage, initPlayground, initFeatures, initStyles, initHinglish, initNet, initModels]) {
  try { init(); } catch (err) { console.error(err); }
}
