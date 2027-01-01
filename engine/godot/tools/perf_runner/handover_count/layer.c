// What each picture hands over to the graphics card, counted as Godot 4.7 does it on a Mac (27 Dec 2026, speed thread). A Vulkan layer, so the cloud can see a crash that only a Mac has.
// Godot's Metal driver collects new uniform sets in a buffer of 64 KB (8 bytes a resource, 16 for one with a sampler) and empties it when the next does not fit. It asks for the free room before it rounds its place up to 16:
// filled to the last byte, "free" is below zero, reads as endless, and the next set goes past the end (SIGBUS in _copy_queue_copy_to_buffer). A picture's end empties the buffer for good.
// The end of a picture is told by a set of MARK bytes that place_time.gd makes after each (AO_FRAME_MARK=1). Out: one line a picture, and one with how many sets there were of each size (497x104 = 497 of 104 bytes), "OVERRUN" where the Mac would have died. See run.sh.
// Each device has its own such buffer, and Godot has more than one: pictures are pressed small (Image.compress) on a device of their own. A cold start, with nothing in user://kept, presses 1,500 of them, and until 2 Jan 2027 their sets were
// counted to the game's: 71 KB in one picture where the game itself handed over 12. Counted now: the game's own device, the one that draws (MARK); the others only for OVERRUN, and as "others" beside each picture.
#include <vulkan/vulkan.h>
#include <vulkan/vk_layer.h>
#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

enum { ROOM = 1 << 16, MARK = 296, SIZES = 512 };
static PFN_vkGetInstanceProcAddr next_instance; static PFN_vkGetDeviceProcAddr next_device; static PFN_vkUpdateDescriptorSets next_update; static VkInstance instance;
static pthread_mutex_t lock = PTHREAD_MUTEX_INITIALIZER; static FILE *out;
enum { DEVICES = 16 };
static VkDevice devices[DEVICES], game; static long places[DEVICES], others;   // game: where the marks are made. Before the first mark (the first picture) every device counts as the game's
static long *place_of(VkDevice d) { int i = 0; while (i < DEVICES - 1 && devices[i] && devices[i] != d) i++; devices[i] = d; return &places[i]; }
static long sets, bytes, ones, filled, taken, pictures, sized[SIZES];   // ones: sets of 8 bytes; taken: with every place rounded up, however often the buffer was emptied

static void picture_done(void) {
	fprintf(out, "picture %ld sets %ld bytes %ld taken %ld ones %ld filled %ld others %ld\n", ++pictures, sets, bytes, taken, ones, filled, others);
	fprintf(out, "sizes %ld", pictures); for (int i = 0; i < SIZES; i++) if (sized[i]) fprintf(out, " %ldx%d", sized[i], i * 8); fprintf(out, "\n"); memset(sized, 0, sizeof sized); fflush(out);
	sets = others = bytes = ones = filled = taken = 0;
}

static VKAPI_ATTR void VKAPI_CALL update(VkDevice d, uint32_t n, const VkWriteDescriptorSet *w, uint32_t nc, const VkCopyDescriptorSet *c) {
	long s = 0; for (uint32_t i = 0; i < n; i++) s += 8L * w[i].descriptorCount * (w[i].descriptorType == VK_DESCRIPTOR_TYPE_COMBINED_IMAGE_SAMPLER ? 2 : 1);
	pthread_mutex_lock(&lock);
	long *place = place_of(d);
	if (s == MARK) { game = d; *place = 0; picture_done(); }
	else if (s) {
		int ours = !game || d == game;
		if (*place > ROOM) { fprintf(out, "OVERRUN in picture %ld at set %ld%s\n", pictures + 1, sets + 1, ours ? "" : " of another device"); *place = 0; }
		if (ROOM - *place < s) { *place = 0; if (ours) filled++; }
		*place = ((*place + 15) & ~15L) + s;
		if (ours) { taken = ((taken + 15) & ~15L) + s; sets++; bytes += s; sized[s / 8 < SIZES ? s / 8 : SIZES - 1]++; ones += s == 8; } else others++;
	}
	pthread_mutex_unlock(&lock); next_update(d, n, w, nc, c);
}

static VKAPI_ATTR VkResult VKAPI_CALL create_instance(const VkInstanceCreateInfo *ci, const VkAllocationCallbacks *a, VkInstance *p) {
	VkLayerInstanceCreateInfo *l = (void *)ci->pNext;
	while (l && !(l->sType == VK_STRUCTURE_TYPE_LOADER_INSTANCE_CREATE_INFO && l->function == VK_LAYER_LINK_INFO)) l = (void *)l->pNext;
	next_instance = l->u.pLayerInfo->pfnNextGetInstanceProcAddr; l->u.pLayerInfo = l->u.pLayerInfo->pNext;
	VkResult r = ((PFN_vkCreateInstance)next_instance(0, "vkCreateInstance"))(ci, a, p); instance = *p;
	if (!out) out = fopen(getenv("AO_HANDOVER_OUT") ? getenv("AO_HANDOVER_OUT") : "/tmp/handover.txt", "w");
	return r;
}
static VKAPI_ATTR VkResult VKAPI_CALL create_device(VkPhysicalDevice pd, const VkDeviceCreateInfo *ci, const VkAllocationCallbacks *a, VkDevice *p) {
	VkLayerDeviceCreateInfo *l = (void *)ci->pNext;
	while (l && !(l->sType == VK_STRUCTURE_TYPE_LOADER_DEVICE_CREATE_INFO && l->function == VK_LAYER_LINK_INFO)) l = (void *)l->pNext;
	PFN_vkGetInstanceProcAddr g = l->u.pLayerInfo->pfnNextGetInstanceProcAddr; next_device = l->u.pLayerInfo->pfnNextGetDeviceProcAddr; l->u.pLayerInfo = l->u.pLayerInfo->pNext;
	VkResult r = ((PFN_vkCreateDevice)g(instance, "vkCreateDevice"))(pd, ci, a, p); next_update = (void *)next_device(*p, "vkUpdateDescriptorSets"); return r;
}
#define GIVE(name, f) if (!strcmp(n, name)) return (PFN_vkVoidFunction)f
VKAPI_ATTR PFN_vkVoidFunction VKAPI_CALL handover_device(VkDevice d, const char *n) {
	GIVE("vkGetDeviceProcAddr", handover_device); GIVE("vkUpdateDescriptorSets", update); return next_device(d, n);
}
VKAPI_ATTR PFN_vkVoidFunction VKAPI_CALL handover_instance(VkInstance i, const char *n) {
	GIVE("vkCreateInstance", create_instance); GIVE("vkCreateDevice", create_device); GIVE("vkGetInstanceProcAddr", handover_instance); GIVE("vkGetDeviceProcAddr", handover_device); GIVE("vkUpdateDescriptorSets", update);
	return next_instance ? next_instance(i, n) : 0;
}
