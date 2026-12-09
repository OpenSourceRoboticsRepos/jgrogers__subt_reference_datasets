#!/bin/bash
# Headless demo: SubT artifact-scoring metric (odometry-only baseline) on a prefix of a_lvl_1.bag.
set -u
PORT=${ROS_MASTER_PORT:-11311}
export ROS_MASTER_URI=http://localhost:${PORT}
RATE=${RATE:-1.0}
BAG_BYTES=${BAG_BYTES:-1850000000}
URL=https://subt-data.s3.amazonaws.com/SubT_Urban_Ckt/a_lvl_1.bag
DATA=/data
mkdir -p $DATA
source /ws/analysis_ws/devel/setup.bash

echo "[demo] 1/3 unit test: subt_artifact_report relative_metric-test (gtest)"
T=$(find /ws/analysis_ws -type f -name 'relative_metric-test' -perm -u+x | head -1)
GTEST_OK=0
if [ -n "$T" ] && "$T"; then GTEST_OK=1; fi

echo "[demo] 2/3 data"
if [ "${FULL_BAG:-0}" = "1" ] && [ -f $DATA/a_lvl_1.bag ]; then
  BAG=$DATA/a_lvl_1.bag
else
  BAG=$DATA/a_lvl_1_prefix.bag
  if [ ! -f $BAG ]; then
    if [ ! -f $DATA/a_lvl_1_head.bag ] || [ $(stat -c%s $DATA/a_lvl_1_head.bag) -lt $BAG_BYTES ]; then
      echo "[demo] downloading first $BAG_BYTES bytes of $URL (8 parallel range requests)"
      step=$(( BAG_BYTES/8 + 1 ))
      for i in 0 1 2 3 4 5 6 7; do
        a=$((i*step)); b=$((a+step-1)); [ $b -ge $BAG_BYTES ] && b=$((BAG_BYTES-1))
        curl -sf --retry 5 -r $a-$b -o $DATA/.part$i $URL &
      done
      wait
      cat $DATA/.part0 $DATA/.part1 $DATA/.part2 $DATA/.part3 $DATA/.part4 $DATA/.part5 $DATA/.part6 $DATA/.part7 > $DATA/a_lvl_1_head.bag
      rm -f $DATA/.part?
    fi
    echo "[demo] rebuilding the index of the truncated bag (rosbag reindex)"
    python /ws/demo/prep_prefix.py $DATA/a_lvl_1_head.bag $BAG || { echo "[demo] RESULT: FAIL (reindex)"; exit 1; }
  fi
fi
rosbag info $BAG > /tmp/baginfo.txt 2>&1; head -11 /tmp/baginfo.txt

echo "[demo] 3/3 roslaunch urban_ckt_launch remap.launch odom_only (scoring node), rate $RATE"
rm -rf /work && cp -r /ws/data/urban /work && ln -s $BAG /work/a_lvl_1.bag && cd /work
roscore -p $PORT >/tmp/roscore.log 2>&1 &
sleep 5
timeout 1800 roslaunch -p $PORT urban_ckt_launch remap.launch bag:=a_lvl_1.bag odom_only:=true \
  course:=alpha config:=2 initialize_flat:=true rviz:=false rate:=$RATE 2>&1 | tee /tmp/launch.log \
  | grep -vE "^\s*$|distance traveled counter|Traveled a total distance|^ \* /|^\s*/"
kill %1 2>/dev/null; wait 2>/dev/null

RMSE=/work/a_lvl_1.bag.odom_only.rmse
echo "[demo] ---- scoring table ($RMSE) ----"
cat $RMSE 2>/dev/null
NROWS=0; [ -f $RMSE ] && NROWS=$(( $(grep -c . $RMSE) - 1 ))
SCORED=$(grep -c "A point scored with residual" /tmp/launch.log)
ALIGNED=$(grep -c "DARPA frame points" /tmp/launch.log)
echo "[demo] gtest_ok=$GTEST_OK darpa_alignments=$ALIGNED scored_reports=$NROWS points_scored_msgs=$SCORED"
if [ $GTEST_OK = 1 ] && [ $NROWS -ge 1 ] && [ $ALIGNED -ge 1 ]; then
  echo "[demo] RESULT: PASS"
else
  echo "[demo] RESULT: FAIL"; exit 1
fi
