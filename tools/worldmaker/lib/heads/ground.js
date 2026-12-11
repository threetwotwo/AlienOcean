// The ground the forest grows on: World Maker sets it to the build's own drawn live ground (layout frame: x east, y north = -island z,
// z up). Replaces world/rock/common/engine_ground.js (the Unreal-era engine bake). gzE(x, y) = height in metres.
let G = null;
module.exports = { gzE: (x, y) => G(x, y), set: f => { G = f; }, bake: "worldmaker drawn ground" };
