# Overview

This repository contains a filesystem benchmark focused specifically on HDD performance.
The results are documented below.

The goal was to identify the optimal general-purpose filesystem with the following properties:

- Filesystem metadata must remain consistent after a power failure
- Filesystem data must remain consistent after a power failure
- Filesystem data integrity must be protected against silent bitrot.
At least, the corrupted file must be detected.
- Optional: Filesystem metadata integrity must be protected against silent bitrot.
It should attempt to recover where possible.
At minimum, the filesystem should remain readable.

# 1. Partitions

Prepare six partitions with a size of at least `test size × 2`.

```
Number  Start (sector)    End (sector)  Size       Code  Name
   1            2048       268435456   128.0 GiB   8300  exfat
   2       268437504       536872959   128.0 GiB   8300  ext4
   3       536872960       805308415   128.0 GiB   8300  ext4 data=journal
   4       805308416      1073743871   128.0 GiB   8300  ext4 + dm-integrity
   5      1073743872      1342179327   128.0 GiB   8300  xfs + dm-integrity
   6      1342179328      1610614783   128.0 GiB   8300  btrfs
```

# 2. Filesystems

**General mount-options description:**

- `rw`: Enables read and write access
- `noatime` and `nodiratime`: Disables access time updates
when files or directories are accessed
(prevents metadata writes on read operations)
- `nodiscard`: Prevents discard operations (used for HDDs)
- `async`: Enables OS caching
(though this may be neutralized by `libaio` and `direct=1` in the [benchmark setup](test_single_partition.sh))
- `uid` and `gid`: Set ownership for user accessibility
- `commit`: Filesystem commit interval (behavior varies by filesystem)

## exfat

This filesystem serves as the performance baseline.

```bash
mkfs.exfat /dev/sda1
mount /dev/sda1 /mnt/p1 -o rw,noatime,nodiratime,nodiscard,async,uid=1000,gid=1000
```

## ext4

Provides filesystem metadata consistency after power loss.

```bash
mkfs.ext4 /dev/sda2
mount /dev/sda2 /mnt/p2 -o rw,noatime,nodiratime,nodiscard,async,commit=15
```

Note: With direct=1 in the benchmark, `commit=15` affects metadata but not data writes.

## ext4 (data=journal)

Provides filesystem metadata and data consistency after power loss.

```bash
mkfs.ext4 /dev/sda3
mount /dev/sda3 /mnt/p3 -o rw,noatime,nodiratime,nodiscard,async,commit=15,journal_async_commit,data=journal
```

Note: `data=journal` disables direct=1 support.

## ext4 + dm-integrity

Provides filesystem metadata and data consistency after power loss and 
metadata and data integrity verification (corruption detection).

dm-integrity is initialized with the default CRC32c algorithm integrity, with a 15-seconds journal commit interval.

```bash
integritysetup format -v --integrity=crc32c --journal-integrity=crc32c /dev/sda4
integritysetup open -v --integrity=crc32c --journal-integrity=crc32c --journal-commit-time=15000 /dev/sda4 sda4-p4

mkfs.ext4 /dev/mapper/sda4-p4
mount /dev/mapper/sda4-p4 /mnt/p4 -o rw,noatime,nodiratime,nodiscard,async,commit=15
```

Note: The filesystem configuration may have durability gaps due to the extended commit interval.

## xfs + dm-integrity

Provides filesystem metadata and data consistency after power loss and 
metadata and data integrity verification (corruption detection).

```bash
integritysetup format -v --integrity=crc32c --journal-integrity=crc32c /dev/sda5
integritysetup open -v --integrity=crc32c --journal-integrity=crc32c --journal-commit-time=15000 /dev/sda5 sda5-p5

mkfs.xfs /dev/mapper/sda5-p5
mount /dev/mapper/sda5-p5 /mnt/p5 -o rw,noatime,nodiratime,nodiscard,async
```

## btrfs

Provides filesystem metadata and data consistency after a power loss.
Metadata can be duplicated to improve recoverability if corruption occurs.
Includes metadata and data integrity verification.

```bash
mkfs.btrfs -m DUP /dev/sda6
mount /dev/sda6 /mnt/p6 -o rw,noatime,nodiratime,nodiscard,async,commit=15,nossd,autodefrag,space_cache=v2,compress=none
```

- `nossd`: Disables SSD-specific optimizations for HDD usage
- `autodefrag`: Enables automatic defragmentation to maintain long-term HDD performance
- `space_cache=v2` and `compress=none`: Internal btrfs optimizations for performance (see [BTRFS documentation](https://btrfs.readthedocs.io/en/latest/btrfs-man5.html#man-btrfs5-mount-options))

Note: Starting with Linux Kernel 6.14, direct I/O (direct=1) has been disabled in BTRFS to prevent data checksum mismatches.

# 3. Experiment

This repository includes two scripts:

- **[test_single_partition.sh](test_single_partition.sh)**:
Defines the benchmark using fio with test suites for sequential read, sequential write, random read, random write, and random read/write.
Detailed parameters are documented within the script.
- **[test_all.sh](test_all.sh)**:
Executes benchmarks sequentially across all six prepared partitions.
# Results

Hardware: SeaGate IRONWOLF Pro 8TB ST8000NT001.  
All measurements in KiB/s.

| suite     | exfat  | ext4   | ext4 data=journal | ext4 + dm-integrity | xfs + dm-integrity | btrfs  |
| --------- | ------ | ------ | ----------------- | ------------------- | ------------------ | ------ |
| read      | 278528 | 281600 | 283648            | 250880              | 263168             | 287744 |
| write     | 278528 | 279552 | 114688            | 65638               | 66764              | 192512 |
| randread  | 2904   | 2882   | 1600              | 2907                | 2916               | 2840   |
| randwrite | 2761   | 2685   | 3543              | 1819                | 1833               | 2727   |
| randrw(r) | 1426   | 1380   | 931               | 965                 | 966                | 2711   |
| randrw(w) | 1428   | 1380   | 931               | 965                 | 966                | 2717   |

[Benchmark Logs](./result/benchmark.log)

![Performance Plot](./result/plot.svg)

