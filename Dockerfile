# CNN-SVO (ICRA 2019) - SVO + Monodepth depth priors, offline mode, in ROS Kinetic.
#
# Two images:
#   1) this Dockerfile: CNN-SVO (vo_monodepth_offline) + plain SVO (vo) + ATE evaluation (CPU)
#   2) docker/Dockerfile.monodepth: Monodepth (ResNet50, model_city2kitti_resnet) GPU inference
#      producing the depth_<i>.npy files read by offline mode (NVIDIA TF1 build, runs on Ampere)
#
# Build:
#   docker build -t osrr/yan99033__cnn-svo:demo .
#   docker build -t osrr/yan99033__cnn-svo:monodepth -f docker/Dockerfile.monodepth docker
# Data (see docker/prepare_kitti.sh): KITTI raw drive + calib, Monodepth checkpoint
# Run (full pipeline for KITTI odometry seq 04, <data> holds kitti_raw/ and model/):
#   docker/run_demo.sh <data> 04
# Inside this image the evaluation is:
#   /demo/run_cnnsvo.sh <seqdir> <seq>   -> CNN-SVO keyframe trajectory + ATE
#   /demo/run_svo.sh    <seqdir> <seq>   -> plain SVO baseline + ATE
FROM ros:kinetic-ros-base-xenial

SHELL ["/bin/bash", "-c"]
ENV DEBIAN_FRONTEND=noninteractive
# Kinetic is EOL: the old ROS apt key expired, refresh it from the ros/rosdistro repo
RUN apt-get update -o Acquire::AllowInsecureRepositories=true -o Acquire::Check-Valid-Until=false || true; \
    apt-get install -y --allow-unauthenticated curl ca-certificates && \
    curl -sSL https://raw.githubusercontent.com/ros/rosdistro/master/ros.key -o /tmp/ros.key && \
    apt-key add /tmp/ros.key && apt-get update && \
    apt-get install -y --no-install-recommends \
      build-essential cmake git wget \
      ros-kinetic-cmake-modules ros-kinetic-cv-bridge ros-kinetic-image-transport \
      ros-kinetic-tf ros-kinetic-libg2o ros-kinetic-nav-msgs ros-kinetic-visualization-msgs \
      ros-kinetic-rospy ros-kinetic-sensor-msgs ros-kinetic-std-msgs \
      libsuitesparse-dev libboost-all-dev libeigen3-dev \
      python-numpy python-matplotlib python-opencv && \
    rm -rf /var/lib/apt/lists/*

# Sophus (old non-templated API used by SVO) and fast (uzh-rpg), as in rpg_svo's install guide
RUN git clone https://github.com/strasdat/Sophus.git /opt/Sophus && cd /opt/Sophus && \
    git checkout a621ff && mkdir build && cd build && cmake .. && make -j"$(nproc)" && make install
RUN source /opt/ros/kinetic/setup.bash && git clone https://github.com/uzh-rpg/fast.git /opt/fast && cd /opt/fast && \
    mkdir build && cd build && cmake .. && make -j"$(nproc)"
ENV fast_DIR=/opt/fast/build G2O_ROOT=/opt/ros/kinetic

COPY . /catkin_ws/src/CNN-SVO
# Online mode (monodepth-cpp + TF C++) is enabled upstream by default; disable it (offline mode only).
# rqt_svo / svo_analysis / vikit_py are GUI and Python analysis packages, not needed for the demo.
RUN cd /catkin_ws/src/CNN-SVO && \
    sed -i 's/SET(ONLINE_MODE TRUE)/SET(ONLINE_MODE FALSE)/' rpg_svo/svo/CMakeLists.txt rpg_svo/svo_ros/CMakeLists.txt && \
    touch rpg_svo/rqt_svo/CATKIN_IGNORE rpg_svo/svo_analysis/CATKIN_IGNORE rpg_vikit/vikit_py/CATKIN_IGNORE && \
    rm -rf docker/data
RUN source /opt/ros/kinetic/setup.bash && cd /catkin_ws && \
    catkin_make -DCMAKE_BUILD_TYPE=Release -j"$(nproc)"

COPY docker/demo /demo
RUN chmod +x /demo/*.sh /demo/*.py
WORKDIR /catkin_ws
CMD ["/demo/run_cnnsvo.sh", "/data/sequences/04", "04"]
