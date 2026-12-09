/// Free the light map and the snow when the room ends.
if (surface_exists(light_surf)) surface_free(light_surf);
if (snow_sys != -1) {
    part_type_destroy(snow_type);
    part_system_destroy(snow_sys);
}
gpu_set_texfilter(true);
