#!/bin/bash
# Plain SVO baseline (svo_ros 'vo' node, same vo_kitti.yaml settings) on one KITTI sequence.
# Images are published by /demo/publish_images.py; 'q' on /svo/remote_key ends the run.
set -e
source /demo/common.sh
SEQDIR=$1; SEQ=$2; TAG=${3:-svo_$SEQ}
start_roscore
rm -rf $HOME/results/CNN_VO; mkdir -p $HOME/results /tmp/svo_trace
cat > /tmp/svo.launch <<LAUNCH
<launch>
  <node pkg="svo_ros" type="vo" name="svo" clear_params="true" output="screen" required="true">
    <rosparam file="\$(find svo_ros)/param/$(cam_yaml $SEQ)" />
    <rosparam file="\$(find svo_ros)/param/vo_kitti.yaml" />
    <param name="cam_topic" value="/camera/image_raw" />
    <param name="accept_console_user_input" value="false" />
    <param name="trace_dir" value="/tmp/svo_trace" />
    <param name="init_rx" value="0.00" /><param name="init_ry" value="0.00" /><param name="init_rz" value="0.00" />
  </node>
</launch>
LAUNCH
roslaunch -p ${ROS_PORT:-11311} /tmp/svo.launch > /tmp/${TAG}.log 2>&1 &
LPID=$!
python2 /demo/publish_images.py "$SEQDIR" $(cam_yaml $SEQ)
wait $LPID || true
tail -3 /tmp/${TAG}.log
mkdir -p ${RESULTS:-/results}/$TAG; cp /tmp/${TAG}.log ${RESULTS:-/results}/$TAG/run.log
evaluate $SEQ $HOME/results/CNN_VO/traj_estimateATE.txt $TAG
