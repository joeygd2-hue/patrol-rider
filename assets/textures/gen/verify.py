# Independent re-open of every texture with Blender's image loader + numpy.
# Usage: blender -b --factory-startup -P verify.py -- <assets/textures dir> <out json>
import bpy, sys, os, json, struct
import numpy as np
root, outp = sys.argv[sys.argv.index('--') + 1:][:2]
rows = []
PERIOD = {'facade_a': (64, 128), 'facade_b': (256, 64), 'facade_c': (256, 128), 'facade_d': (256, 256), 'concrete_color': (128, 128), 'concrete_normal': (128, 128), 'concrete_rough': (128, 128)}
for sub in ('facade', 'road'):
    for fn in sorted(os.listdir(os.path.join(root, sub))):
        if not fn.endswith('.png'):
            continue
        p = os.path.join(root, sub, fn)
        with open(p, 'rb') as f:
            head = f.read(33)
        w0, h0, bits, ctype = struct.unpack('>IIBB', head[16:26])
        mode = {0: 'L', 2: 'RGB', 4: 'LA', 6: 'RGBA'}[ctype]
        img = bpy.data.images.load(p)
        img.colorspace_settings.name = 'Non-Color'
        img.alpha_mode = 'STRAIGHT'
        w, h = img.size
        a = np.empty(w * h * 4, np.float32)
        img.pixels.foreach_get(a)
        a = a.reshape(h, w, 4)[::-1] * 255.0          # row 0 = top
        nch = 4 if mode == 'RGBA' else 3
        px = a[:, :, :nch]
        mean = [round(float(v), 2) for v in px.reshape(-1, nch).mean(axis=0)]
        std = round(float(px[:, :, :3].mean(axis=2).std()), 2)
        lr = float(np.abs(px[:, 0] - px[:, -1]).mean())           # wrap seam, left vs right column
        tb = float(np.abs(px[0] - px[-1]).mean())                 # wrap seam, top vs bottom row
        cd = np.abs(px[:, 1:] - px[:, :-1]).mean(axis=(0, 2))    # every neighbouring-column pair
        rd = np.abs(px[1:] - px[:-1]).mean(axis=(1, 2))
        col, row = float(cd.mean()), float(rd.mean())
        per = PERIOD.get(fn.replace('_night_cool', '').replace('_night', '')[:-4])
        if per:   # structured tile: compare the wrap edge with the same structural edge inside the tile
            ilr = float(np.mean([cd[x - 1] for x in range(per[0], w, per[0])]))
            itb = float(np.mean([rd[y - 1] for y in range(per[1], h, per[1])]))
        else:     # noise tile: compare with the largest neighbouring pair anywhere in the tile
            ilr, itb = float(cd.max()), float(rd.max())
        rows.append(dict(file=sub + '/' + fn, bytes=os.path.getsize(p), size='%dx%d' % (w, h), ihdr='%dx%d %d-bit' % (w0, h0, bits), mode=mode, depth=img.depth,
                         mean=mean, lum_std=std, seam_lr=round(lr, 2), nbr_col=round(col, 2), seam_tb=round(tb, 2), nbr_row=round(row, 2), ref_lr=round(ilr, 2), ref_tb=round(itb, 2), ref_kind='interior same edge' if per else 'max interior pair',
                         min=float(px[:, :, :3].min()), max=float(px[:, :, :3].max())))
        bpy.data.images.remove(img)
json.dump(rows, open(outp, 'w'), indent=1)
for r in rows:
    print('VER %-34s %8d %-9s %-4s mean=%s std=%.1f LR=%.2f (avg %.2f, %s %.2f) TB=%.2f (avg %.2f, ref %.2f) range=%d..%d' % (r['file'], r['bytes'], r['size'], r['mode'], r['mean'], r['lum_std'], r['seam_lr'], r['nbr_col'], r['ref_kind'], r['ref_lr'], r['seam_tb'], r['nbr_row'], r['ref_tb'], r['min'], r['max']))
