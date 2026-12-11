#!/bin/bash
# Prepare a KITTI odometry sequence from the KITTI *raw* synced drive it was cut from
# (the odometry colour archive is 65 GB; one raw drive is 1-5 GB) plus the Monodepth checkpoint.
# Usage: docker/prepare_kitti.sh <data> <seq>   (seq in 04 07 05 06 09 10)
# Result: <data>/sequences/<seq>/{image_2/%06d.png, times.txt}, <data>/model/model_city2kitti_resnet.*
set -e
DATA=$(realpath "$1"); SEQ=$2
HERE=$(cd "$(dirname "$0")/.." && pwd)
case $SEQ in   # odometry sequence -> raw drive, first frame, last frame (KITTI odometry devkit)
  04) DRIVE=2011_09_30_drive_0016; S=0; E=270 ;;
  05) DRIVE=2011_09_30_drive_0018; S=0; E=2760 ;;
  06) DRIVE=2011_09_30_drive_0020; S=0; E=1100 ;;
  07) DRIVE=2011_09_30_drive_0027; S=0; E=1100 ;;
  09) DRIVE=2011_09_30_drive_0033; S=0; E=1590 ;;
  10) DRIVE=2011_09_30_drive_0034; S=0; E=1200 ;;
  *) echo "sequence $SEQ not mapped"; exit 1 ;;
esac
mkdir -p "$DATA/kitti_raw" "$DATA/model" "$DATA/sequences/$SEQ/image_2"
cd "$DATA/kitti_raw"
[ -f ${DRIVE}_sync.zip ] || curl -L -O https://s3.eu-central-1.amazonaws.com/avg-kitti/raw_data/$DRIVE/${DRIVE}_sync.zip
DATE=${DRIVE:0:10}
[ -d $DATE/${DRIVE}_sync/image_02 ] || unzip -q ${DRIVE}_sync.zip "$DATE/${DRIVE}_sync/image_02/*"
for i in $(seq $S $E); do
  ln -f $DATE/${DRIVE}_sync/image_02/data/$(printf %010d $i).png "$DATA/sequences/$SEQ/image_2/$(printf %06d $((i-S))).png"
done
cp "$HERE/eval/ground_truth/kitti_ground_truth/${SEQ}_times.txt" "$DATA/sequences/$SEQ/times.txt"
# Monodepth ResNet50 cityscapes->kitti checkpoint (original UCL host is offline; Wayback copy)
cd "$DATA/model"
if [ ! -f model_city2kitti_resnet.index ] && [ ! -f model_city2kitti_resnet.meta ]; then
  [ -f model_city2kitti_resnet.zip ] || curl -L -o model_city2kitti_resnet.zip \
    "http://web.archive.org/web/20180331093643id_/http://visual.cs.ucl.ac.uk:80/pubs/monoDepth/models/model_city2kitti_resnet.zip"
  unzip -o -q model_city2kitti_resnet.zip
fi
echo "[prepare] sequence $SEQ: $(ls "$DATA/sequences/$SEQ/image_2" | wc -l) images, $(wc -l < "$DATA/sequences/$SEQ/times.txt") timestamps"
