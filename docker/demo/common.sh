#!/bin/bash
# Shared helpers: camera yaml for a KITTI sequence number, roscore startup.
source /opt/ros/kinetic/setup.bash
source /catkin_ws/devel/setup.bash
cam_yaml() {
  case "$1" in
    00|01|02) echo camera_kitti00-02.yaml ;;
    03) echo camera_kitti03.yaml ;;
    *) echo camera_kitti04-12.yaml ;;
  esac
}
start_roscore() {
  export ROS_MASTER_URI=http://localhost:${ROS_PORT:-11311}
  roscore -p ${ROS_PORT:-11311} > /tmp/roscore.log 2>&1 &
  for i in $(seq 30); do rostopic list >/dev/null 2>&1 && return 0; sleep 1; done
  echo "roscore did not start"; exit 1
}
evaluate() {  # evaluate <seq> <estimate file> <tag>
  local seq=$1 est=$2 tag=$3
  local out=${RESULTS:-/results}/$tag
  mkdir -p "$out"; cp "$est" "$out/traj_estimate_ATE.txt"
  local gt=/catkin_ws/src/CNN-SVO/eval/ground_truth/kitti_ground_truth
  local n_kf=$(wc -l < "$est")
  local ate=$(cd /catkin_ws/src/CNN-SVO/eval && python2 evaluate_ate_scale.py $gt/$seq.txt "$est" $gt/${seq}_times.txt --plot "$out/ate.png" 2>/dev/null | tail -1)
  local span=$(awk 'NR==1{a=$1} {b=$1} END{printf "%.1f-%.1f s", a, b}' "$est")
  local seqlen=$(tail -1 $gt/${seq}_times.txt | awk '{printf "%.1f s", $1}')
  echo "[demo] $tag seq $seq: keyframes=$n_kf covering $span of $seqlen ATE_RMSE_m=$ate"
}
