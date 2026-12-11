#!/bin/bash
# Full pipeline on one KITTI odometry sequence: data prep, Monodepth GPU inference,
# CNN-SVO (offline mode) and plain SVO, ATE against the repo's ground truth.
# Usage (from the repo root): docker/run_demo.sh <data> [seq=04] [runs=5]
set -e
DATA=$(realpath "$1"); SEQ=${2:-04}; RUNS=${3:-5}
docker/prepare_kitti.sh "$DATA" "$SEQ"
case $SEQ in 00|01|02) WH="1232 376";; 03) WH="1232 376";; *) WH="1216 370";; esac
docker run --rm --gpus all --name osrr_cnnsvo_md -v "$DATA":/data osrr/yan99033__cnn-svo:monodepth \
  python /opt/infer_depth.py /data/sequences/$SEQ /data/model/model_city2kitti_resnet $WH
for r in $(seq $RUNS); do
  docker run --rm --name osrr_cnnsvo -e ROS_DOMAIN_ID=1 -v "$DATA":/data -e RESULTS=/data/results \
    osrr/yan99033__cnn-svo:demo /demo/run_cnnsvo.sh /data/sequences/$SEQ $SEQ cnnsvo_${SEQ}_run$r
done
docker run --rm --name osrr_cnnsvo -e ROS_DOMAIN_ID=1 -v "$DATA":/data -e RESULTS=/data/results \
  osrr/yan99033__cnn-svo:demo /demo/run_svo.sh /data/sequences/$SEQ $SEQ svo_${SEQ}
