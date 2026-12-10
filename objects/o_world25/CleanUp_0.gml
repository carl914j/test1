/// Free the light map, the snow surface and the snow when the room ends.
if (surface_exists(light_surf)) surface_free(light_surf);
if (surface_exists(snow_surf)) surface_free(snow_surf);
if (snow_sys != -1) {
    part_type_destroy(snow_type);
    part_system_destroy(snow_sys);
}
gpu_set_texfilter(true);
