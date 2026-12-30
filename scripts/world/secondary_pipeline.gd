extends "res://scripts/world/solar_pipeline.gd"
## A second, optional pipeline sharing only the solar pass's scene. All
## access, including material record updates, stays on the render thread.
## No recursive traversal. An illuminated hit costs a second, visibility ray.
const Source := preload("res://scripts/world/solar_pipeline.gd")
const BOUNCE := 1
const REFLECTION := 2
const FORMAT := RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT
const USAGE := RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT
const PAYLOAD := """
struct Return {
	vec3 normal;
	float distance_m;
	vec3 albedo;
};
"""
const SECONDARY_HIT := COMMON + """
#extension GL_EXT_buffer_reference : require
""" + PAYLOAD + """
layout(location=0) rayPayloadInEXT Return hit;
// BLAS inputs are the immutable packed triangle arrays with 12-byte
// vertex stride. Read their existing device addresses, no geometry copy.
layout(buffer_reference, std430, buffer_reference_align=4) readonly buffer Mesh {
	float v[];
};
struct Part {
	Mesh mesh;
	uint tint;
	uint triangle_count;
};
layout(set=0,binding=3,std430) readonly buffer Parts { Part parts[]; };

void main() {
	hit.distance_m = 0.;
	if (gl_InstanceID >= parts.length()) return;
	Part part = parts[gl_InstanceID];
	if (uint(gl_PrimitiveID) >= part.triangle_count) return;
	int j = 9*gl_PrimitiveID;
	vec3 a = vec3(part.mesh.v[j],part.mesh.v[j+1],part.mesh.v[j+2]);
	vec3 b = vec3(part.mesh.v[j+3],part.mesh.v[j+4],part.mesh.v[j+5]);
	vec3 c = vec3(part.mesh.v[j+6],part.mesh.v[j+7],part.mesh.v[j+8]);
	vec3 n = cross(gl_ObjectToWorldEXT*vec4(b-a,0.),gl_ObjectToWorldEXT*vec4(c-a,0.));
	n *= inversesqrt(max(dot(n,n),1.e-24));
	hit.normal = dot(n,gl_WorldRayDirectionEXT)>0. ? -n : n;
	hit.albedo = unpackUnorm4x8(part.tint).rgb;
	hit.distance_m = gl_HitTEXT;
}
"""
const SECONDARY_MISS := COMMON + PAYLOAD + """
layout(location=0) rayPayloadInEXT Return hit;
void main() { hit.distance_m=0.; }
"""
const SECONDARY_GENERATE := COMMON + RASTER + Horizon.READ + PAYLOAD + """
layout(rgba16f,set=0,binding=2) uniform restrict writeonly image2D indirect;
layout(location=0) rayPayloadEXT Return hit;

vec3 incoming(vec3 origin,vec3 direction,float reach) {
	traceRayEXT(terrain,gl_RayFlagsOpaqueEXT,0xff,0,0,0,origin,.002,direction,reach,0);
	if (hit.distance_m<=0.) return vec3(0.);
	float cosine = max(dot(hit.normal,pc.sun.xyz),0.);
	if (cosine<=0.) return vec3(0.);
	vec3 p = origin + direction*hit.distance_m + hit.normal*.003;
	if (ridge_blocks(p,pc.sun.xyz,0)) return vec3(0.);
	vec3 reflected = hit.albedo*cosine*(1.-smoothstep(.72*reach,reach,hit.distance_m));
	// A miss clears the sentinel. On occlusion skip all material loads.
	hit.distance_m=1.;
	traceRayEXT(terrain,gl_RayFlagsOpaqueEXT|gl_RayFlagsTerminateOnFirstHitEXT|
		gl_RayFlagsSkipClosestHitShaderEXT,0xff,0,0,0,p,.002,pc.sun.xyz,94.,0);
	return hit.distance_m>0. ? vec3(0.) : reflected;
}

// Octahedral 5+5 bit world normal, exactly representable in binary16.
float guide(vec3 n) {
	n /= max(dot(abs(n),vec3(1.)),1.e-8);
	vec2 e = n.z>=0. ? n.xy : (1.-abs(n.yx))*mix(vec2(-1.),vec2(1.),greaterThanEqual(n.xy,vec2(0.)));
	vec2 q = round((.5+.5*e)*31.);
	return q.x+32.*q.y;
}

void main() {
	ivec2 size = ivec2(gl_LaunchSizeEXT.xy);
	ivec2 pixel = ivec2(gl_LaunchIDEXT.xy);
	ivec2 mirror = pixel+ivec2(size.x,0);
	vec2 uv = (vec2(pixel)+.5)/vec2(size);
	ivec2 src = ivec2(uv*vec2(textureSize(depth_map,0)));
	vec3 p = relative_pos(src);
	float d = length(p);
	vec4 diffuse = vec4(0.);
	vec4 specular = vec4(0.);
	if (d>0.001 && d<28.) {
		vec3 dx = tangent_at(src,ivec2(1,0),p);
		vec3 dy = tangent_at(src,ivec2(0,1),p);
		vec3 n = cross(dy,dx);
		n *= inversesqrt(max(dot(n,n),1.e-24));
		if (dot(n,p)>0.) n *= -1.;
		vec3 origin = pc.eye.xyz+(p+n*clamp(min(length(dx),length(dy))*.14,.002,.012));
		float blend = 1.-smoothstep(18.,28.,d);
		int modes = int(pc.eye.w);
		if ((modes&1)!=0 && d<18. && dot(n,n)>.99) {
			// Cosine-weighted strata. An adjacent 2x2 block rotates the
			// pattern through four phases without a frame-dependent seed.
			vec3 x = normalize(cross(abs(n.y)<.9 ? vec3(0.,1.,0.) : vec3(1.,0.,0.),n));
			vec3 y = cross(n,x);
			int count = pc.sun.w>4. ? 4 : pc.sun.w>1. ? 2 : 1;
			float offset = float((pixel.x&1)+2*(pixel.y&1));
			for (int i=0;i<count;++i) {
				float r2=(float(i)+.125+.25*offset)/float(count);
				float phi=2.39996323*float(i)+1.57079633*offset;
				vec3 ray=n*sqrt(1.-r2)+sqrt(r2)*(x*cos(phi)+y*sin(phi));
				diffuse.rgb += incoming(origin,ray,10.);
			}
			diffuse.rgb *= (1.-smoothstep(12.,18.,d))/float(count);
		}
		if ((modes&2)!=0 && dot(n,n)>.99) {
			specular.rgb = incoming(origin,reflect(p/d,n),24.)*blend;
		}
		diffuse.a=d;
		specular.a=guide(n);
	}
	imageStore(indirect,pixel,diffuse);
	imageStore(indirect,mirror,specular);
}
"""
var _parts := RID()
var _table := PackedByteArray()
var _room := 0


static func extent(view:Vector2i) -> Vector2i:
	# One launch writes two adjacent half-width lobes. Cap traversal at
	# 960 x 540 cells even in a supersampled or ultrawide viewport.
	var scale := minf(.5,minf(960./view.x,540./view.y))
	return Vector2i(clampi(ceili(view.x*scale),1,960),clampi(ceili(view.y*scale),1,540))


func prepare(device:RenderingDevice) -> bool:
	if not device or not device.has_feature(RenderingDevice.SUPPORTS_BUFFER_DEVICE_ADDRESS) \
			or not device.texture_is_format_supported_for_usage(FORMAT,USAGE):
		return _fail("Secondary ray buffers unavailable")
	return _program(device,SECONDARY_GENERATE,SECONDARY_MISS,SECONDARY_HIT)


func target(size:Vector2i) -> RID:
	var format := RDTextureFormat.new()
	format.width=2*size.x
	format.height=size.y
	format.format=FORMAT
	format.usage_bits=USAGE
	return rd.texture_create(format,RDTextureView.new())


func _upload(source:Source,colors:Dictionary) -> bool:
	# Use the actual TLAS order even if the new dictionary has arrived
	# in a different insertion order. The old scene may have been reused.
	var table := PackedByteArray()
	table.resize(source._capacity*16)
	table.fill(0)
	var start := 0
	for key in source._placed:
		var mesh:Array=source._meshes[key]
		var address:=rd.buffer_get_device_address(mesh[1])
		if address==0:return _fail("Missing secondary vertex address")
		var pigments:Array=colors.get(key,[])
		for i in source._placed[key].size():
			var albedo:Color=pigments[i] if i<pigments.size() else Color(.14,.135,.13)
			table.encode_u64(start,address)
			table.encode_u32(start+8,albedo.to_abgr32())
			table.encode_u32(start+12,mesh[2])
			start+=16
	if _table==table:return true
	if _room<table.size():
		if _parts.is_valid():rd.free_rid(_parts)
		_parts=rd.storage_buffer_create(table.size(),table)
		if not _parts.is_valid():return _fail("Secondary material buffer")
		_room=table.size()
	elif rd.buffer_update(_parts,0,table.size(),table)!=OK:
		return _fail("Secondary material upload")
	_table=table
	return true


func gather(source:Source,colors:Dictionary,depth:RID,dst:RID,size:Vector2i,
		view:Transform3D,projection:Projection,sun:Vector3,rays:int,modes:int) -> bool:
	if modes<1 or modes>3 or not source._tlas.is_valid() or not sun.is_normalized():
		return _fail("Invalid secondary scene")
	if not _upload(source,colors):return false
	return _dispatch(source._tlas,depth,dst,size,view,projection,sun,rays,source.horizon.buffer,_parts,modes)


func dispose() -> void:
	if rd and _parts.is_valid():rd.free_rid(_parts)
	_table.clear()
	super.dispose()
