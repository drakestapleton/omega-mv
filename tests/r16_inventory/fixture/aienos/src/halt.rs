// SPDX-License-Identifier: LicenseRef-SRCL-1.3
// Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
pub fn halt() -> ! {
    loop {
        core::hint::spin_loop();
    }
}
