# CLAUDE.md

## What this is

CNN-SVO (Loo et al., ICRA 2019): SVO (semi-direct monocular visual odometry, uzh-rpg) modified so that
each new keyframe's depth-filter seeds are initialised from a single-image depth prediction (Monodepth,
Godard et al. 2017) instead of the average/minimum scene depth. Evaluated on KITTI odometry 00-10 and
Oxford RobotCar with keyframe-trajectory ATE (RMSE after sim(3) alignment).

## Layout

- `rpg_svo/svo`: SVO library. `frame_handler_monodepth.cpp` (offline mode), `frame_handler_online.cpp`
  (online mode, needs monodepth-cpp + TensorFlow C++), `initialization_monodepth.cpp`,
  `depth_filter.cpp::initializeSeedsWithDepths` (the paper's change).
- `rpg_svo/svo_ros`: ROS 1 nodes. `vo_monodepth_offline` reads `<sequence_path>/<image_folder>/%06d.png`,
  `<sequence_path>/<depth_folder>/depth_<i>.npy` (float64 depth in metres, 2-D) and `times.txt`, and
  writes `~/results/CNN_VO/traj_estimate_ATE.txt` (keyframes, `t x y z qx qy qz qw`). `vo` is plain SVO
  on an image topic (quits on `q` sent to `/svo/remote_key`, writes `traj_estimateATE.txt`).
  Params: `param/vo_kitti.yaml`, `param/camera_kitti*.yaml`; launch files in `launch/offline|online`.
- `rpg_vikit`: vikit helpers. `eval/`: ATE script (`evaluate_ate_scale.py`, python2) and KITTI GT 00-10.

## Build

ROS Kinetic catkin workspace; deps Sophus (a621ff, non-templated), uzh-rpg/fast, g2o (ros-kinetic-libg2o).
`ONLINE_MODE` is TRUE upstream in both CMakeLists (README says otherwise); set it FALSE unless
monodepth-cpp and a TF C++ build are installed under `~/catkin_ws/src/CNN-VO/monodepth`.

## Docker (replication)

- `Dockerfile`: ROS Kinetic image with the workspace built in offline mode, plus `/demo` scripts
  (`docker/demo/`: `run_cnnsvo.sh`, `run_svo.sh`, `publish_images.py`, `common.sh`).
- `docker/Dockerfile.monodepth`: NVIDIA TF1 (23.03-tf1-py3, Ampere-capable) image with upstream Monodepth
  and `docker/monodepth/infer_depth.py`, which writes the depth_<i>.npy files the way monodepth-cpp
  computes them (512x256, flip post-processing, resize, depth = 0.3128 / disp).
- `docker/prepare_kitti.sh <data> <seq>`: builds a KITTI odometry sequence from the KITTI raw drive it
  was cut from, and fetches the Monodepth `model_city2kitti_resnet` checkpoint (Wayback copy).
- `docker/run_demo.sh <data> [seq] [runs]`: whole pipeline; prints `[demo] <tag> seq <s>: keyframes=N ATE_RMSE_m=X`.
