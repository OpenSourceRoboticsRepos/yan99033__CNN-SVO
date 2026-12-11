---
venue: ICRA
year: 2019
repo: yan99033__CNN-SVO
url: https://github.com/yan99033/CNN-SVO
commit: d5591ea
paper: "CNN-SVO: Improving the Mapping in Semi-Direct Visual Odometry Using Single-Image Depth Prediction"
languages: C++ (SVO, vikit), Python (evaluation)
ros: ROS 1 Kinetic (catkin)
upstream_docker: none
replication_files: "CLAUDE.md, Dockerfile, docker/Dockerfile.monodepth, docker/monodepth/infer_depth.py, docker/demo/{common.sh,run_cnnsvo.sh,run_svo.sh,publish_images.py}, docker/prepare_kitti.sh, docker/run_demo.sh"
base_image: "ros:kinetic-ros-base-xenial (CNN-SVO/SVO); nvcr.io/nvidia/tensorflow:23.03-tf1-py3 (Monodepth inference)"
gpu_required: "yes for Monodepth inference (CNN-SVO/SVO themselves run on CPU)"
data: "downloaded KITTI raw drives 2011_09_30_drive_0016 (odometry seq 04, 1.1 GB) and drive_0027 (seq 07, 4.4 GB); Monodepth model_city2kitti_resnet checkpoint (644 MB, Wayback Machine copy)"
demo: "Monodepth ResNet50 GPU inference writes depth_<i>.npy per frame, then CNN-SVO offline mode and plain SVO run on KITTI odometry 04 and 07 (5 runs each) and the repo's ATE script scores the keyframe trajectories"
run_command: "docker build -t osrr/yan99033__cnn-svo:demo . && docker build -t osrr/yan99033__cnn-svo:monodepth -f docker/Dockerfile.monodepth docker && docker/run_demo.sh <data> 04 5"
result: success
result_detail: "CNN-SVO completes KITTI 04 and 07 in 5/5 runs with median keyframe ATE 0.89 m (paper 2.44) and 4.28 m (paper 6.51); plain SVO loses tracking after 12-13 s of 28 s on seq 04 and after 19 s of 114 s on seq 07 in 5/5 runs (paper: 58.40 m on 04, fails on 07)"
fixes: "ONLINE_MODE forced FALSE (TRUE upstream, needs monodepth-cpp + TF C++); author's frozen Monodepth graph (Google Drive) and UCL model host gone: public model_city2kitti_resnet from the Wayback Machine; TF1 on Ampere via NVIDIA TF1 container; offline depth .npy files generated with a script mirroring monodepth-cpp; uzh-rpg/fast cmake needs ROS OpenCV on the path; trace_dir must exist; KITTI odometry frames taken from the raw drives instead of the 65 GB colour archive; plain SVO driven by an image publisher plus 'q' on /svo/remote_key"
image_size: "2.45 GB (demo) + 16.5 GB (monodepth)"
build_minutes: 10
work_minutes: 95
date: "2026-12-11"
---

## Summary

The earlier run (2026-12-07) skipped this repository as `skipped_nn` because it needs Monodepth
inference. This rerun on the GPU machine runs the whole pipeline. A pretrained Monodepth (ResNet50,
Cityscapes then KITTI) runs on the RTX 3080 Laptop GPU and writes the per-frame depth maps for the
repository's offline mode. CNN-SVO (`vo_monodepth_offline`) and plain SVO (`vo`, same `vo_kitti.yaml`
settings) then run on KITTI odometry sequences 04 and 07, and `eval/evaluate_ate_scale.py` scores the
keyframe trajectories against the bundled ground truth. This reproduces the paper's main claim.
CNN-SVO tracks both sequences to the end in every run, with ATE at or below the paper's numbers.
Plain SVO loses tracking early in every run.

## Repository

HEAD d5591ea (2019-06-13): `rpg_svo` (SVO modified with `FrameHandlerMonodepth`, depth-filter seeds
initialised from CNN depth), `rpg_vikit`, `eval/` (ATE script, KITTI 00-10 and RobotCar ground truth),
no Docker, no pretrained network, no depth maps. The README says online mode is disabled by default, but
both CMakeLists set `ONLINE_MODE TRUE`.

## Steps

1. Read the code. Offline mode reads `<seq>/image_2/%06d.png`, `<seq>/<depth_folder>/depth_<i>.npy`
   (must be a 2-D float64 array; values are used directly as **depth** in metres, despite the README's
   word "disparity") and `<seq>/times.txt`. Online mode converts Monodepth's disparity to depth with
   `depth = 0.3128 / (disp + 1e-5)` and gets it from monodepth-cpp. monodepth-cpp resizes the image to
   512x256, runs the image and its mirror, combines them with Monodepth's post-processing, and resizes
   back to the camera size.
2. Network weights. The author's frozen graph (Google Drive id `1UdGwRp2...`) returns 404, and
   `visual.cs.ucl.ac.uk` (Monodepth's model host) shows "Site not available". The Wayback Machine has
   `model_city2kitti_resnet.zip` (644 MB, 2018 snapshot). This is the ResNet50 variant the paper names,
   pretrained on Cityscapes and fine-tuned on KITTI. The paper's own fine-tuned network (KITTI raw
   without odometry 00-10, with brightness augmentation) was never released.
3. Monodepth image: `nvcr.io/nvidia/tensorflow:23.03-tf1-py3` (TF 1.15.5, which sees the sm_86 GPU) plus
   upstream monodepth b76bee4 for the model code. `docker/monodepth/infer_depth.py` does the same
   processing as monodepth-cpp/online mode:
   - crops the image to the camera YAML width, as `adaptShape` does;
   - runs the 512x256 image and its flip as one batch, then applies the post-processing;
   - resizes the disparity to 1216x370 and writes `0.3128/(disp+1e-5)` as float64 `.npy`.
   Timing: 271 frames in 11.6 s (42.7 ms/frame) and 1101 frames in 35.6 s (32 ms/frame).
4. Data. KITTI odometry 04 and 07 are frames 0-270 of raw `2011_09_30_drive_0016` and frames 0-1100 of
   `2011_09_30_drive_0027` (same rectified images). Downloading those two drives (5.5 GB) replaces the
   65 GB odometry colour archive. `times.txt` comes from the repo's `eval/ground_truth`.
5. CNN-SVO image (ROS Kinetic, Sophus a621ff, uzh-rpg/fast, ros-kinetic-libg2o):
   - The first build failed at fast: `Could not find a package configuration file provided by "OpenCV"`.
     Fixed by sourcing ROS so cmake finds ROS's OpenCV 3.
   - Online mode is switched off with `sed` on the copies inside the image.
   - `rqt_svo`, `svo_analysis` and `vikit_py` are CATKIN_IGNOREd.
   - The catkin build succeeded.
6. First runs:
   - `terminate ... Could not open tracefile`: SVO_TRACE writes to `trace_dir` (`/home/user/results`
     in the YAML). Fixed by passing an existing `trace_dir`.
   - The plain SVO wrapper hung because `wait` also waited for roscore. Fixed by waiting on the
     roslaunch PID.
   - The ATE output went to the wrong folder: `local a=.. b=$a` expands too early. Fixed.
7. Plain SVO has no file-reading node. `publish_images.py` publishes the same cropped grayscale frames
   at 5 Hz with the KITTI timestamps, then sends `q` on `/svo/remote_key`. The node then writes its
   keyframe trajectory.
8. The paper reports the median of 5 runs. Here: 5 CNN-SVO runs and 5 SVO runs on each sequence,
   because the threaded depth filter makes runs nondeterministic.

## Result

Keyframe-trajectory ATE (RMSE in m after sim(3) alignment, repo's `evaluate_ate_scale.py`):

| seq | CNN-SVO runs (all reach the end) | CNN-SVO median | paper CNN-SVO | plain SVO (5 runs) | paper SVO |
|---|---|---|---|---|---|
| 04 (271 frames, 28.1 s) | 1.80, 1.94, 0.60, 0.81, 0.89 | **0.89** | 2.44 | lost after 12.2-13.1 s in 5/5 runs | 58.40 |
| 07 (1101 frames, 114.3 s) | 1.78, 4.28, 6.01, 10.99, 2.44 | **4.28** | 6.51 | lost after 19 s in 5/5 runs | X (fails) |

```
[monodepth] RESULT: 1101 depth maps written (1101 new) in 35.6 s (32.4 ms/frame)
[demo] cnnsvo_04_run5 seq 04: keyframes=269 covering 0.0-28.1 s of 28.1 s ATE_RMSE_m=0.894323
[demo] svo_04_run5 seq 04: keyframes=119 covering 0.0-12.5 s of 28.1 s ATE_RMSE_m=0.287317
[demo] cnnsvo_07_run2 seq 07: keyframes=993 covering 0.0-113.4 s of 114.3 s ATE_RMSE_m=4.280779
[demo] svo_07_run2 seq 07: keyframes=178 covering 0.0-19.0 s of 114.3 s ATE_RMSE_m=0.607169
```

The small SVO ATE values only cover the part tracked before the loss, so they are not comparable.

- In 4 of 5 seq 07 runs, SVO stays lost from 19 s to about 109 s. It relocalises only when the loop
  brings the car back near the start, which leaves a 90 s gap in its trajectory.
- CNN-SVO bridges short losses with its constant-velocity model (1-27 relocalising frames on 04,
  2 on 07) and covers the whole sequence every time.

## How to reproduce

```
git clone -b osrr-replication https://github.com/OpenSourceRoboticsRepos/yan99033__CNN-SVO.git
cd yan99033__CNN-SVO
docker build -t osrr/yan99033__cnn-svo:demo .
docker build -t osrr/yan99033__cnn-svo:monodepth -f docker/Dockerfile.monodepth docker
docker/run_demo.sh <data> 04 5     # also 07; downloads the KITTI raw drive and the Monodepth checkpoint into <data>
```

`run_demo.sh` runs `prepare_kitti.sh`, then the Monodepth container (`--gpus all`), then N CNN-SVO runs and
one SVO run. Results (trajectory, `ate.png`, `run.log` per run) go to `<data>/results/<tag>/`.

## Limitations / notes

- Network: the public Monodepth `model_city2kitti_resnet`, not the authors' own fine-tuned model. The
  public model's KITTI split may include frames of the odometry sequences, so its depth may be better
  on 04/07 than the paper's network was. This could explain ATE below the paper's.
- Disparity to depth uses the online mode's constant 0.3128 for every sequence. No eq. (5) focal
  rescaling (707/718, below 2%).
- Only 2 of the 11 KITTI sequences were run, and none of the Oxford RobotCar sequences. RobotCar needs
  its SDK and cropping, and its ground truth is called unreliable in the paper.
- The paper's plain SVO completes seq 04 (58.40 m). Here it loses tracking in all runs. It is fed the
  same frames at 5 Hz through ROS, with the same `vo_kitti.yaml` parameters as CNN-SVO; the authors'
  exact baseline settings are unknown.
- No training was needed: the paper's network is pretrained. The GPU is used only for inference.
  CNN-SVO, SVO and evaluation run on CPU. A CPU-only path exists if Monodepth is run on CPU (not tried).
- Hardware: RTX 3080 Laptop (16 GB). Inference uses batch 2 at 512x256, as in the paper; nothing
  was shrunk.
