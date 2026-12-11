#!/usr/bin/env python
"""Monodepth inference for CNN-SVO offline mode (mirrors monodepth-cpp / CNN-SVO online mode).

usage: infer_depth.py <seqdir> <checkpoint path (without extension)> <cam_width> <cam_height>
Reads <seqdir>/image_2/%06d.png, crops to cam_width like CNN-SVO's adaptShape, runs Monodepth
(ResNet50 encoder) on the 512x256 image and its mirror, combines them with Monodepth's
post-processing, resizes the disparity to the camera size and writes
<seqdir>/depth/depth_<i>.npy = 0.3128 / (disp + 1e-5) as float64 (what read_npy.h expects).
"""
import os, sys, glob, time
import numpy as np
import cv2
import tensorflow as tf
from monodepth_model import MonodepthModel, monodepth_parameters

seqdir, ckpt, W, H = sys.argv[1], sys.argv[2], int(sys.argv[3]), int(sys.argv[4])
DISP_TO_DEPTH = 0.3128  # frame_handler_online.cpp default: (focal * baseline) / image width
outdir = os.path.join(seqdir, 'depth'); os.makedirs(outdir, exist_ok=True)
imgs = sorted(glob.glob(os.path.join(seqdir, 'image_2', '*.png')))

params = monodepth_parameters(encoder='resnet50', height=256, width=512, batch_size=2, num_threads=1,
                              num_epochs=1, do_stereo=False, wrap_mode='border', use_deconv=False,
                              alpha_image_loss=0, disp_gradient_loss_weight=0, lr_loss_weight=0,
                              full_summary=False)
left = tf.placeholder(tf.float32, [2, 256, 512, 3])
model = MonodepthModel(params, 'test', left, None)
cfg = tf.ConfigProto(allow_soft_placement=True); cfg.gpu_options.allow_growth = True
sess = tf.Session(config=cfg)
sess.run(tf.global_variables_initializer()); sess.run(tf.local_variables_initializer())
tf.train.Saver().restore(sess, ckpt)
print('GPU available:', tf.test.is_gpu_available(cuda_only=True), flush=True)

def post_process_disparity(disp):  # from monodepth_main.py
    _, h, w = disp.shape
    l_disp = disp[0]; r_disp = np.fliplr(disp[1]); m_disp = 0.5 * (l_disp + r_disp)
    l, _ = np.meshgrid(np.linspace(0, 1, w), np.linspace(0, 1, h))
    l_mask = 1.0 - np.clip(20 * (l - 0.05), 0, 1); r_mask = np.fliplr(l_mask)
    return r_mask * l_disp + l_mask * r_disp + (1.0 - l_mask - r_mask) * m_disp

t0 = time.time(); done = 0
for i, p in enumerate(imgs):
    out = os.path.join(outdir, 'depth_%d.npy' % i)
    if os.path.exists(out):  # resumable
        continue
    img = cv2.cvtColor(cv2.imread(p), cv2.COLOR_BGR2RGB)[:H, :W]
    x = cv2.resize(img, (512, 256), interpolation=cv2.INTER_LINEAR).astype(np.float32) / 255.0
    disp = sess.run(model.disp_left_est[0], feed_dict={left: np.stack([x, np.fliplr(x)])})
    d = post_process_disparity(disp.squeeze()).astype(np.float32)
    d = cv2.resize(d, (W, H), interpolation=cv2.INTER_LINEAR)
    depth = DISP_TO_DEPTH / (d + 1e-5)
    np.save(out, depth.astype(np.float64))
    done += 1
    if i % 100 == 0:
        print('[monodepth] %d/%d median depth %.2f m' % (i, len(imgs), float(np.median(depth))), flush=True)
dt = time.time() - t0
print('[monodepth] RESULT: %d depth maps written (%d new) in %.1f s (%.1f ms/frame)' %
      (len(imgs), done, dt, 1000 * dt / max(done, 1)), flush=True)
