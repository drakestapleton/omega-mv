// SPDX-License-Identifier: LicenseRef-SRCL-1.3
// Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
int usleep(unsigned);

int wait_marker(volatile int *m) {
    while (*m == 0) {
        usleep(10);
    }
    return 0;
}
