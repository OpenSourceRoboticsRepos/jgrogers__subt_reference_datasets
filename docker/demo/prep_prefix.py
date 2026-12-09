#!/usr/bin/env python
"""Turn the first N bytes of a published (indexed, lz4-chunked) bag into a valid bag.

The bag header still points at the index at the end of the full 13.8 GB file, so zero index_pos
(marking the bag as unindexed) and let rosbag rebuild the index from the complete chunks
(same as `rosbag reindex`, the truncated last chunk is dropped)."""
import shutil, struct, sys
import rosbag

src, dst = sys.argv[1], sys.argv[2]
tmp = dst + '.tmp'
shutil.copyfile(src, tmp)
with open(tmp, 'r+b') as f:
    head = f.read(4096)
    assert head.startswith(b'#ROSBAG V2.0\n'), 'not a ROS bag v2'
    i = head.index(b'index_pos=') + len(b'index_pos=')
    f.seek(i)
    f.write(struct.pack('<Q', 0))
b = rosbag.Bag(tmp, 'a', allow_unindexed=True)
n = 0
try:
    for _ in b.reindex():
        n += 1
except Exception as e:  # truncated trailing chunk
    print('reindex stopped at truncated tail: %r' % (e,))
b.close()
shutil.move(tmp, dst)
print('reindexed %d chunks -> %s' % (n, dst))
