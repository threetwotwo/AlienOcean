// eye_shine.js (Eyes v11 EYESHINE, 21 Nov 2026): ONE parameter set for the iris argentea (the guanine-platelet mirror behind/among the iris
// pigment), read by every renderer of the eye: the Fish Viewer (tools/viewer/viewer.html eye material), the glTF/Unreal export (export.js
// T_Eyes_Shine + material params) and the Eye Designer front end. No renderer keeps its own numbers.
//
// Why (Gary 21 Nov 09:11Z "washed out, darker darks, more golden gold; what happened to the glints and sparkles of the old designer?"):
// the old Eye Designer drew the argentea as a live shader (designer17/eye_designer_page.html: uSilver mirror, uIrid thin film, uSpark platelet
// glints). The builder baked only a constant grey-blue "still share" of it INTO the iris colour, which lifted the darks and muddied the gold.
// Root fix: the iris colour is pure pigment (iris_designer.js EYESHINE=1); the mirror is a material, lit by the scene.
//
// The real structure (papers/process/research/fish_eye.md; Land 1972 "The physics and biology of animal reflectors"; Denton & Nicol 1965;
// Gur et al. 2018 guanine crystals): the argentea is a stack of thin guanine platelets (n 1.83) in cytoplasm (n 1.33). A stack whose spacing is
// even reflects one band (gold, copper, green) and the band moves toward blue as the view tilts (lambda(th) = lambda0 sqrt(1 - sin^2 th / n^2));
// a stack with mixed spacing reflects all bands (silver). Platelets are not perfectly flat to the iris: the mirror is a soft lobe, and the few
// platelet clusters tilted exactly toward the light flash as single sparkles that move as the eye turns. Pigment (melanophores, xanthophores
// in the stroma) lies over the mirror and filters it; where there is no mirror the iris is as dark as its pigment.
//
// Per texel/vertex inputs (iris_designer.js at(): .shine = [mirror, spark, film]) x these per-look constants = the whole material.

const lin = h => [1, 3, 5].map(i => Math.pow(parseInt(String(h).slice(i, i + 2), 16) / 255, 2.2));
const sq = x => x * x;
// the thin-film/multilayer band at optical path l (nm): same curve as the old designer's film() so the two read alike
function band(l) { const c = [Math.exp(-sq((l - 610) / 55)), Math.exp(-sq((l - 545) / 45)), Math.exp(-sq((l - 460) / 40))]; return c.map(v => v * 1.6 + 0.08); }
// the stack's peak (nm at normal view) whose band colour is nearest the look's reflector colour (chromaticity), so silverC sets lambda0
function peakOf(rgb) { const n = c => { const s = c[0] + c[1] + c[2] || 1; return c.map(v => v / s); }, t = n(rgb); let best = 560, bd = 9;
  for (let l = 420; l <= 680; l += 2) { const b = n(band(l)), d = sq(b[0] - t[0]) + sq(b[1] - t[1]) + sq(b[2] - t[2]); if (d < bd) { bd = d; best = l; } } return best; }

// Round 2 (21 Nov, after the independent critique v11wip/critique_v11.md A3): wide energy-conserving lobe (rough 0.5, the albedo loses what the
// mirror takes), pigment filters twice (in and out, never brightens), n_eff 1.38 (the low-index gaps set the path; view starts in water),
// glints are flakes fixed in iris space, stack-coloured, clustered in arcs round the pupil, lit by a world-space sun; the water environment
// numbers live here too so the viewer and the Unreal material function read the same values (no renderer keeps its own numbers).
// look = record paint.eye.look (iris_designer fields). Returns plain numbers; colours linear.
function params(look, env) {
  const lk = Object.assign({ silver: 0.3, spark: 0.4, irid: 0.5 }, look || {});
  const c = lk.silverC ? lin(lk.silverC) : [0.62, 0.66, 0.68], mx = Math.max(1e-4, ...c);
  const sat = (mx - Math.min(...c)) / mx;                                  // how coloured the reflector is: 0 = silver (mixed spacing)
  const E = Object.assign({                                                // the water round the fish (shallow lagoon); a level overrides these
    window: [1.6, 1.6, 1.5], side: [0.045, 0.10, 0.12], floor: [0.004, 0.012, 0.018], window_edge: [0.62, 0.74], sun: [0.25, 0.92, 0.3], sun_lobe: 0.25
  }, env || {});
  return {
    v: 2, src: "cage/parts/eye_shine.js",
    stack: c.map(v => +(v / mx).toFixed(4)),                               // reflector colour at normal view, normalised (F0 tint)
    reflect: +(lk.shine_reflect ?? 0.85).toFixed(3),                        // peak reflectance of a full mirror texel (guanine stacks 0.5-0.9; Land 1972)
    peak_nm: peakOf(c), ordered: +Math.max(0.25, sat).toFixed(3),          // lambda0; share of the stack that is ordered (band), floor 0.25 so silver still shifts
    n_eff: 1.38,                                                           // effective index for the band's blue shift with angle
    drift_floor: 0.85,                                                     // the band stops at 0.85 lambda0 (stacks are imperfect: gold drifts to green, not violet)
    hue_drift: 0.6,                                                        // how far the colour follows the band as the view tilts (x ordered x film)
    rough: +(lk.shine_rough ?? 0.5).toFixed(3),                            // platelet tilt spread (about +-20 deg) as the mirror lobe's roughness
    filter: +(lk.shine_filter ?? 0.5).toFixed(3),                          // how much the pigment over the mirror tints it (two passes, never brightens)
    irid: +(+lk.irid).toFixed(3), spark: +(+lk.spark).toFixed(3),          // record look.irid (film) and look.spark (glint density)
    spark_tilt: 0.35,                                                      // glint facet tilt spread (rad), the same distribution as the lobe
    spark_cell: 0.06, spark_r: [0.01, 0.03],                               // flakes fixed in iris space: cell and flake radius in iris radii (2:1 round the pupil)
    spark_gain: 1.8, spark_pow: 4, spark_colour: 0.85, spark_arcs: 3,      // few bright, most faint; stack-coloured; clustered in ~3 arcs round the pupil
    spark_accept: [0.990, 0.998], spark_window: [0.72, 0.80, 0.6],          // facet-to-sun acceptance (cos) and window acceptance (y range, weight)
    edge_fade: 0.94,                                                       // mirror fades out over the last 6 % of the iris radius (the limbus)
    env: E
  };
}
module.exports = { params, peakOf, band };
