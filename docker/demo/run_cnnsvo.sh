#!/bin/bash
# CNN-SVO offline mode on one KITTI odometry sequence.
# Usage: run_cnnsvo.sh <seqdir with image_2/ depth/ times.txt> <seq number> [tag]
# Writes the keyframe trajectory and prints the ATE (RMSE, sim(3)-aligned, repo's eval script).
set -e
source /demo/common.sh
SEQDIR=$1; SEQ=$2; TAG=${3:-cnnsvo_$SEQ}
start_roscore
rm -rf $HOME/results/CNN_VO; mkdir -p $HOME/results /tmp/svo_trace
cat > /tmp/cnnsvo.launch <<LAUNCH
<launch>
  <node pkg="svo_ros" type="vo_monodepth_offline" name="svo" clear_params="true" output="screen" required="true">
    <rosparam file="\$(find svo_ros)/param/$(cam_yaml $SEQ)" />
    <rosparam file="\$(find svo_ros)/param/vo_kitti.yaml" />
    <param name="sequence_path" value="$SEQDIR" />
    <param name="image_folder" value="image_2" />
    <param name="depth_folder" value="depth" />
    <param name="trace_dir" value="/tmp/svo_trace" />
    <param name="init_rx" value="0.00" /><param name="init_ry" value="0.00" /><param name="init_rz" value="0.00" />
  </node>
</launch>
LAUNCH
roslaunch -p ${ROS_PORT:-11311} /tmp/cnnsvo.launch > /tmp/${TAG}.log 2>&1 || true
grep -c "stage relocalizing" /tmp/${TAG}.log | sed 's/^/[demo] relocalizing frames: /'
tail -3 /tmp/${TAG}.log
mkdir -p ${RESULTS:-/results}/$TAG; cp /tmp/${TAG}.log ${RESULTS:-/results}/$TAG/run.log
evaluate $SEQ $HOME/results/CNN_VO/traj_estimate_ATE.txt $TAG
