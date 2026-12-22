# dui prefers Direct3D 12 on Windows, but without a GPU that means WARP, and Windows 11 24H2's WARP
# (10.0.26100.9711 and earlier) crashes on dui's fragment shader. So the tests draw with Vulkan on
# Mesa's lavapipe, which setup.nu installs and registers, chosen through SDL's GPU driver hint.
export def --env use-lavapipe [tools: string = 'C:\tools'] {
	load-env {
		SDL_GPU_DRIVER: vulkan
		SDL_VULKAN_LIBRARY: ($tools | path join vulkan x64 vulkan-1.dll)
	}

	# Under Arm's x64 emulation, code lavapipe compiles for the CPU's reported features hits
	# illegal instructions; SSE 4.1 runs.
	let alt_arch = $env.PROCESSOR_ARCHITEW6432? | default ""
	if $env.PROCESSOR_ARCHITECTURE == ARM64 or $alt_arch == ARM64 {
		load-env {GALLIUM_OVERRIDE_CPU_CAPS: sse4.1}
	}
}
