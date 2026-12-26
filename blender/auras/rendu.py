"""Scène Blender commune aux épiques (renard, horloge, cerf) : caméra de face, lumières, carte graphique si elle est là."""
import math

def scene(cote, echelle, lampes, passes=14):
    """lampes : (lieu, énergie, couleur, taille). L'image va de -echelle/2 à echelle/2, vue de face (vers +y)."""
    import bpy
    from mathutils import Vector as V
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
    sc.collection.objects.link(cam)
    cam.location, cam.rotation_euler, cam.data.type, cam.data.ortho_scale = (0, -8, 0), (math.pi / 2, 0, 0), "ORTHO", echelle
    sc.camera = cam
    for lieu, e, c, t in lampes:
        o = bpy.data.objects.new("L", bpy.data.lights.new("L", "AREA"))
        o.data.energy, o.data.size, o.data.color, o.location = e, t, c, lieu
        o.rotation_euler = (-V(lieu)).to_track_quat("-Z", "Y").to_euler()
        sc.collection.objects.link(o)
    sc.render.engine, sc.cycles.samples, sc.cycles.use_denoising, sc.cycles.max_bounces = "CYCLES", passes, True, 3
    q = bpy.context.preferences.addons["cycles"].preferences
    try:
        q.compute_device_type = "OPTIX"
        q.get_devices()
        for d in q.devices:
            d.use = d.type == "OPTIX"
        sc.cycles.device = "GPU"
    except TypeError:
        pass  # pas de carte NVIDIA : le processeur suffit, en plus lent
    sc.render.resolution_x = sc.render.resolution_y = cote
    sc.render.film_transparent, sc.view_settings.view_transform = True, "Standard"
    sc.render.image_settings.file_format, sc.render.image_settings.color_mode = "PNG", "RGBA"
    return sc

def image(sc, chemin):
    import bpy
    sc.render.filepath = chemin
    bpy.ops.render.render(write_still=True)
