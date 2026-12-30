extends RefCounted
## Read capabilities, never infer them from a GPU name. Standard Godot has
## ray queries but no Streamline singleton. Neither the export nor the GL
## fallback should require NVIDIA headers, binaries or a custom engine.
# Keep the prototype inactive until reversal, stop and HUD alignment
# have passed on the integrated renderer. Saved choices survive this gate.
const MOTION_VALIDATED := false
# A driver accepting a request does not verify presentation, latency or
# shutdown when the next camera has no DLSS pass. Test these independently.
const DRIVER_FRAMES_VALIDATED := false
const SCALES := [1., 2./3., .58, .5, 1.]
# Session-only. A failed pipeline must not be retried on every unrelated
# Apply. Leave the player's preference intact for a later launch.
static var motion_failed := false
static var rays_failed := false
static var secondary_failed := false
var rays := false
var secondary := false
var shutter := false
var motion := false
var dlss_mode := -1
var frames := false


func detect(forward: bool) -> void:
	rays = false
	secondary = false
	shutter = false
	motion = false
	dlss_mode = -1
	frames = false
	if not forward or DisplayServer.get_name()=="headless":return
	var device := RenderingServer.get_rendering_device()
	if not device:return
	# Our ray generation pass uses GL_EXT_ray_tracing. Never request shader
	# compilation on Compatibility, Mobile, or an unsupported device.
	rays = supports_sun(device)
	secondary = rays and device.has_feature(RenderingDevice.SUPPORTS_BUFFER_DEVICE_ADDRESS) \
		and device.texture_is_format_supported_for_usage(RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT, \
			RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT)
	# Shutter samples movement within an actual frame. Only presenting
	# synthetic frames depends on the interpolation validation gate.
	shutter = RenderingServer.get_current_rendering_driver_name()=="vulkan" \
		and device.texture_is_format_supported_for_usage(RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT, \
			RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT)
	motion = MOTION_VALIDATED and shutter
	if not Engine.has_singleton(&"Streamline"):return
	var sl := Engine.get_singleton(&"Streamline")
	if not sl or not sl.has_method(&"get_capability"):return
	if not ClassDB.class_has_integer_constant(&"Viewport",&"SCALING_3D_MODE_DLSS"):return
	if not _supports(sl,&"STREAMLINE_CAPABILITY_DLSS"):return
	dlss_mode = ClassDB.class_get_integer_constant(&"Viewport",&"SCALING_3D_MODE_DLSS")
	if not DRIVER_FRAMES_VALIDATED:return
	# The NVIDIA renderer schedules interpolation from the DLSS pass
	# and enables low-latency Reflex while generated frames are active.
	frames = ClassDB.class_has_method(&"Viewport",&"set_frame_generation") \
		and ClassDB.class_has_method(&"Viewport",&"get_frame_generation") \
		and _supports(sl,&"STREAMLINE_CAPABILITY_DLSS_G") \
		and _supports(sl,&"STREAMLINE_CAPABILITY_REFLEX")


static func supports_sun(device: RenderingDevice) -> bool:
	return device!=null and RenderingServer.get_current_rendering_driver_name()=="vulkan" \
		and device.has_feature(RenderingDevice.SUPPORTS_RAYTRACING_PIPELINE) and device.has_feature(RenderingDevice.SUPPORTS_BUFFER_DEVICE_ADDRESS) \
		and device.texture_is_format_supported_for_usage(RenderingDevice.DATA_FORMAT_R8_UNORM, \
			RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT)


static func _supports(sl: Object, feature: StringName) -> bool:
	if not ClassDB.class_has_integer_constant(&"Streamline",feature):return false
	return sl.call(&"get_capability",ClassDB.class_get_integer_constant(&"Streamline",feature))==true


func set_generation(view: Viewport, active: bool) -> void:
	# Only the presentation swapchain may interpolate. A secondary orbital
	# camera, probe or preview has no presentation interval of its own.
	if not frames or not view is Window or view.get_parent()!=null:return
	if view.call(&"get_frame_generation")!=active:view.call(&"set_frame_generation",active)
	# A readback can verify that the request was accepted. It cannot
	# count presents at the driver or guarantee that Reflex is running.
	if active and view.call(&"get_frame_generation")!=true:
		frames=false
		push_warning("The NVIDIA renderer rejected the frame generation request.")
