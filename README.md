# pixel_kernel_6.18

Builds a 6.18 kernel for the Pixel 7 Pro (`cheetah` / `pantah`) from the [GrapheneOS kernel source](https://github.com/GrapheneOS/kernel_common-6.18) (`17-qpr2-pixel`), matched to the prebuilt modules from [GrapheneOS/device_google_pixel-kernels_6.18](https://github.com/GrapheneOS/device_google_pixel-kernels_6.18).

Work in progress: currently builds and verifies the 6.18 kernel `Image` against the GrapheneOS `pantah` prebuilt modules (vermagic, symbol CRCs, and BTF structure layouts). Driver partition packaging will be enabled once GrapheneOS ships an official 6.18 OTA release for `cheetah`. Do not flash a standalone `Image` onto a 6.1 ROM.

Not affiliated with or endorsed by GrapheneOS.
