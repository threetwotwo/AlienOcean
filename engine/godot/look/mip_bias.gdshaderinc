// Which level a read really gets, 0.1.0 (water and light thread, 23 Dec 2026). When a picture is drawn small and enlarged, or smoothed over time (TAA), Godot gives
// every sampler with mip levels a bias (log2 of the scale, and half a level more for TAA: -1.75 at .42). The bias moves textureLod too: who asks for level 1 gets level 0.
// Fine for a painted texture, wrong where a level MEANS something: a mirror's blurred copy, or waves whose missing part is counted by the level asked for. Metal has no
// such bias on older chips, so the same picture differed between the Mac and the cloud. Here it is measured: level k of mip_ruler (adapters/godot/mip_ruler.gd) holds k.
//   textureLod(tex, uv, lod - mip_bias())      gets the level lod on every machine
global uniform sampler2D mip_ruler : filter_linear_mipmap, repeat_disable;
float mip_bias() { return textureLod(mip_ruler, vec2(0.5), 4.0).r - 4.0; }
