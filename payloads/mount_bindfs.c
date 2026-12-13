#include <errno.h>
#include <stdio.h>
#include <string.h>
#include <sys/mount.h>

int main(int argc, char **argv) {
    if (argc != 3) {
        fprintf(stderr, "usage: mount_bindfs source target\n");
        return 2;
    }
    if (mount("bindfs", argv[2], 0, argv[1]) != 0) {
        fprintf(stderr, "mount_bindfs: %s\n", strerror(errno));
        return 1;
    }
    return 0;
}
