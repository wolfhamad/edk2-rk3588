/** @file
 *
 *  RK3588 GOP framebuffer keepalive for the Orange Pi 5 Pro.
 *
 *  AcpiPlatformDxe patches AGOP from PcdAcpiForceGop before the operating
 *  system receives the ACPI tables. This helper does not expose synthetic
 *  display-controller devices. When enabled, its _INI method keeps the
 *  VOP clock gates required by the firmware GOP framebuffer enabled.
 *
 *  The method runs during OS ACPI namespace initialization, not during
 *  UEFI setup or while the firmware boot menu is displayed.
 *
 *  SPDX-License-Identifier: BSD-2-Clause-Patent
 *
 **/

#include "AcpiTables.h"

//
// Patched by AcpiPlatformDxe from PcdAcpiForceGop.
//
Name (AGOP, Zero)

//
// RK3588 CRU gate registers:
//
//   CRU base:      0xFD7C0000
//   CLKGATE_CON52: 0xFD7C08D0
//   CLKGATE_CON53: 0xFD7C08D4
//
// The upper 16 bits of each write are the write-mask. A zero in the
// selected lower bit enables the corresponding clock.
//
// Keep both root/source gates and the VOP output clocks enabled. This
// covers ACLK_VOP, HCLK_VOP, DCLK_VOP0..3 and PCLK_VOP_ROOT, along with
// the parent gates needed to keep those clock paths alive.
//
OperationRegion (CRUG, SystemMemory, 0xFD7C08D0, 0x08)
Field (CRUG, DWordAcc, NoLock, Preserve) {
  G052, 32,
  G053, 32
}

//
// This is a firmware/OS coordination device only. It does not represent
// the VOP or any HDMI/DP/DSI controller to the operating system.
//
Device (GOPK) {
  Name (_HID, "PNP0C02")
  Name (_UID, 0x3588)
  Name (_STA, 0x0F)

  Name (_CRS, ResourceTemplate () {
    Memory32Fixed (ReadWrite, 0xFD7C08D0, 0x08)
  })

  Method (_INI, 0, NotSerialized) {
    If (AGOP) {
      G052 = 0x3F0F0000
      G053 = 0x00070000
    }
  }
}
