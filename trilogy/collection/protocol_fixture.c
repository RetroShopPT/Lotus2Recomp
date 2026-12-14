/* Synthetic protocol fixture. Never packaged or used as a game adapter. */
#define _POSIX_C_SOURCE 200809L
#include <inttypes.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <time.h>

static unsigned char rgba[256000], pcm[16];

static void pause_seconds(void) {
    struct timespec delay = {2, 0};
    nanosleep(&delay, NULL);
}

int main(int argc, char **argv) {
    if (argc != 3 || strcmp(argv[1], "--pal")) return 2;
    FILE *f = fopen(argv[2], "rb");
    if (!f) return 2;
    int mode = fgetc(f);
    fclose(f);
    if (mode == 3) { pause_seconds(); return 2; }
    if (mode == 4) { puts("WRONG"); fflush(stdout); return 2; }
    puts("READY 1 320 200 48000");
    fflush(stdout);
    uint64_t field = 0;
    char line[128];
    while (fgets(line, sizeof line, stdin)) {
        if (!strcmp(line, "QUIT\n")) { puts("BYE"); fflush(stdout); return 0; }
        unsigned p1, p2, n;
        if (sscanf(line, "STEP %u %u %u", &p1, &p2, &n) != 3) return 2;
        if (mode == 1) { puts("FRAME 0 1 1 1 999999999 0"); fflush(stdout); continue; }
        if (mode == 2) { puts("FRAME 0 1 1 1 256000 4"); fwrite(rgba,1,16,stdout); fflush(stdout); return 2; }
        if (mode == 5) { pause_seconds(); return 2; }
        field += n;
        memset(rgba, (int)(field & 255), sizeof rgba);
        memset(pcm, (int)(p1 & 31), sizeof pcm);
        printf("FRAME 0 %" PRIu64 " %" PRIu64 " %" PRIu64 " 256000 4\n", field,field*10,field*20);
        fwrite(rgba,1,sizeof rgba,stdout);
        fwrite(pcm,1,sizeof pcm,stdout);
        fflush(stdout);
    }
    return 0;
}
