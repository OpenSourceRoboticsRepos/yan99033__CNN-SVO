#!/usr/bin/env python2
"""Publish a KITTI sequence (image_2/*.png, times.txt) as mono8 images for the plain SVO node,
cropped like CNN-SVO's adaptShape (to the camera yaml width), then send 'q' to stop SVO."""
import sys, os, time, cv2, rospy, yaml
from sensor_msgs.msg import Image
from std_msgs.msg import String
from cv_bridge import CvBridge
seqdir, camyaml = sys.argv[1], sys.argv[2]
cam = yaml.safe_load(open(os.path.join('/catkin_ws/src/CNN-SVO/rpg_svo/svo_ros/param', camyaml)))
W = cam['cam_width']
times = [float(l) for l in open(os.path.join(seqdir, 'times.txt')) if l.strip()]
rospy.init_node('kitti_publisher')
pub = rospy.Publisher('/camera/image_raw', Image, queue_size=50)
key = rospy.Publisher('/svo/remote_key', String, queue_size=1)
br = CvBridge()
while pub.get_num_connections() == 0 and not rospy.is_shutdown():
    time.sleep(0.2)
time.sleep(1.0)
rate = float(os.environ.get('PUB_HZ', '5'))
def send(i):
    img = cv2.imread(os.path.join(seqdir, 'image_2', '%06d.png' % i), 0)[:, :W]
    msg = br.cv2_to_imgmsg(img, 'mono8'); msg.header.stamp = rospy.Time.from_sec(times[i]); msg.header.seq = i
    pub.publish(msg)
for i in range(len(times)):
    send(i); time.sleep(1.0 / rate)
time.sleep(1.0)
key.publish(String('q')); time.sleep(0.5)
send(len(times) - 1)  # processUserActions() runs inside the image callback
print('[publisher] sent %d images' % len(times))
