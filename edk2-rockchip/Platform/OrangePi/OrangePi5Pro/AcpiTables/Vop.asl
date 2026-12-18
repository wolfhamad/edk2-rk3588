/** @file
 *
 *  RK3588 display pipeline ACPI description and Force GOP keepalive.
 *
 *  The display devices are described so the OS can discover the RK3588
 *  display pipeline when native display support is desired. When
 *  AcpiForceGop is enabled, AcpiPlatformDxe sets AGOP and these devices
 *  report _STA = 0, matching the FDT Force GOP behavior.
 *
 *  The GOP keepalive device is deliberately separate from the display
 *  devices. Its _INI method runs during OS ACPI initialization (not during
 *  UEFI setup) and leaves the VOP clock gates enabled.
 *
 *  SPDX-License-Identifier: BSD-2-Clause-Patent
 *
 **/

#include "AcpiTables.h"

//
// Patched by AcpiPlatformDxe from PcdAcpiForceGop before OS handoff.
//
Name (AGOP, Zero)

//
// RK3588 CRU_GATE_CON52 / CRU_GATE_CON53. The write-mask upper half selects
// the lower-half bits to update. A zero gate bit means that the clock is on.
//
// CON52: VOP root clocks (0-3), HCLK_VOP (8), ACLK_VOP (9),
//        DCLK_VOP0_SRC (10), DCLK_VOP1_SRC (11), DCLK_VOP2_SRC (12),
//        DCLK_VOP0 (13).
// CON53: DCLK_VOP1 (0), DCLK_VOP2 (1), DCLK_VOP3 (2).
//
OperationRegion (CRUG, SystemMemory, 0xFD7C08D0, 0x08)
Field (CRUG, DWordAcc, NoLock, Preserve) {
  G052, 32,
  G053, 32
}

//
// The VOP and VO1 domains are already powered when GOP is active. These
// resources intentionally have no-op _ON/_OFF methods: the OS can retain
// a reference to the domains, but cannot power them down underneath GOP.
//
PowerResource (VOPR, 0, 0) {
  Method (_STA, 0, NotSerialized) {
    Return (One)
  }

  Method (_ON, 0, NotSerialized) {
    Return (Zero)
  }

  Method (_OFF, 0, NotSerialized) {
    Return (Zero)
  }
}

PowerResource (VO1R, 0, 0) {
  Method (_STA, 0, NotSerialized) {
    Return (One)
  }

  Method (_ON, 0, NotSerialized) {
    Return (Zero)
  }

  Method (_OFF, 0, NotSerialized) {
    Return (Zero)
  }
}

//
// This device reserves only the two CRU gate registers used by the keepalive.
// Its _INI executes when the OS loads the ACPI namespace, not in DXE.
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

  Method (_PR0, 0, NotSerialized) {
    If (AGOP) {
      Return (Package () {
        \_SB.VOPR,
        \_SB.VO1R
      })
    }

    Return (Package () {})
  }
}

//
// Video Output Processor (VOP2).
//
Device (VOP0) {
  Name (_HID, "PRP0001")
  Name (_UID, 0)
  Name (_CCA, Zero)
  Method (_STA, 0, NotSerialized) {
    If (AGOP) {
      Return (Zero)
    }

    Return (0x0F)
  }

  Name (_CRS, ResourceTemplate () {
    Memory32Fixed (ReadWrite, 0xFDD90000, 0x4200)
    Memory32Fixed (ReadWrite, 0xFDD95000, 0x1000)
    Interrupt (ResourceConsumer, Level, ActiveHigh, Shared) { 188 }
  })

  Name (_DSD, Package () {
    ToUUID ("daffd814-6eba-4d8c-8a91-bc9bbf4aa301"),
    Package () {
      Package () { "compatible", "rockchip,rk3588-vop" }
    }
  })
}

//
// VOP IOMMU. It shares the VOP interrupt.
//
Device (IOM0) {
  Name (_HID, "PRP0001")
  Name (_UID, 0)
  Name (_CCA, Zero)
  Method (_STA, 0, NotSerialized) {
    If (AGOP) {
      Return (Zero)
    }

    Return (0x0F)
  }

  Name (_CRS, ResourceTemplate () {
    Memory32Fixed (ReadWrite, 0xFDD97E00, 0x100)
    Memory32Fixed (ReadWrite, 0xFDD97F00, 0x100)
    Interrupt (ResourceConsumer, Level, ActiveHigh, Shared) { 188 }
  })

  Name (_DSD, Package () {
    ToUUID ("daffd814-6eba-4d8c-8a91-bc9bbf4aa301"),
    Package () {
      Package () {
        "compatible",
        Package () { "rockchip,rk3588-iommu", "rockchip,rk3568-iommu" }
      }
    }
  })
}

//
// DSI display controllers.
//
Device (DSI0) {
  Name (_HID, "PRP0001")
  Name (_UID, 0)
  Method (_STA, 0, NotSerialized) {
    If (AGOP) {
      Return (Zero)
    }

    Return (0x0F)
  }

  Name (_CRS, ResourceTemplate () {
    Memory32Fixed (ReadWrite, 0xFDE20000, 0x10000)
    Interrupt (ResourceConsumer, Level, ActiveHigh, Exclusive) { 199 }
  })

  Name (_DSD, Package () {
    ToUUID ("daffd814-6eba-4d8c-8a91-bc9bbf4aa301"),
    Package () {
      Package () { "compatible", "rockchip,rk3588-mipi-dsi2" }
    }
  })
}

Device (DSI1) {
  Name (_HID, "PRP0001")
  Name (_UID, 1)
  Method (_STA, 0, NotSerialized) {
    If (AGOP) {
      Return (Zero)
    }

    Return (0x0F)
  }

  Name (_CRS, ResourceTemplate () {
    Memory32Fixed (ReadWrite, 0xFDE30000, 0x10000)
    Interrupt (ResourceConsumer, Level, ActiveHigh, Exclusive) { 200 }
  })

  Name (_DSD, Package () {
    ToUUID ("daffd814-6eba-4d8c-8a91-bc9bbf4aa301"),
    Package () {
      Package () { "compatible", "rockchip,rk3588-mipi-dsi2" }
    }
  })
}

//
// DisplayPort transmitters.
//
Device (DP00) {
  Name (_HID, "PRP0001")
  Name (_UID, 0)
  Method (_STA, 0, NotSerialized) {
    If (AGOP) {
      Return (Zero)
    }

    Return (0x0F)
  }

  Name (_CRS, ResourceTemplate () {
    Memory32Fixed (ReadWrite, 0xFDE50000, 0x4000)
    Interrupt (ResourceConsumer, Level, ActiveHigh, Exclusive) { 193 }
  })

  Name (_DSD, Package () {
    ToUUID ("daffd814-6eba-4d8c-8a91-bc9bbf4aa301"),
    Package () {
      Package () { "compatible", "rockchip,rk3588-dp" }
    }
  })
}

Device (DP01) {
  Name (_HID, "PRP0001")
  Name (_UID, 1)
  Method (_STA, 0, NotSerialized) {
    If (AGOP) {
      Return (Zero)
    }

    Return (0x0F)
  }

  Name (_CRS, ResourceTemplate () {
    Memory32Fixed (ReadWrite, 0xFDE60000, 0x4000)
    Interrupt (ResourceConsumer, Level, ActiveHigh, Exclusive) { 194 }
  })

  Name (_DSD, Package () {
    ToUUID ("daffd814-6eba-4d8c-8a91-bc9bbf4aa301"),
    Package () {
      Package () { "compatible", "rockchip,rk3588-dp" }
    }
  })
}

//
// HDMI transmitters. The separate HDMI audio/I2S device is intentionally
// not hidden by this setting.
//
Device (HDM0) {
  Name (_HID, "PRP0001")
  Name (_UID, 0)
  Method (_STA, 0, NotSerialized) {
    If (AGOP) {
      Return (Zero)
    }

    Return (0x0F)
  }

  Name (_CRS, ResourceTemplate () {
    Memory32Fixed (ReadWrite, 0xFDE80000, 0x20000)
    Interrupt (ResourceConsumer, Level, ActiveHigh, Exclusive) {
      201, 202, 203, 204, 392
    }
  })

  Name (_DSD, Package () {
    ToUUID ("daffd814-6eba-4d8c-8a91-bc9bbf4aa301"),
    Package () {
      Package () { "compatible", "rockchip,rk3588-dw-hdmi-qp" }
    }
  })
}

Device (HDM1) {
  Name (_HID, "PRP0001")
  Name (_UID, 1)
  Method (_STA, 0, NotSerialized) {
    If (AGOP) {
      Return (Zero)
    }

    Return (0x0F)
  }

  Name (_CRS, ResourceTemplate () {
    Memory32Fixed (ReadWrite, 0xFDEA0000, 0x20000)
    Interrupt (ResourceConsumer, Level, ActiveHigh, Exclusive) {
      205, 206, 207, 208, 393
    }
  })

  Name (_DSD, Package () {
    ToUUID ("daffd814-6eba-4d8c-8a91-bc9bbf4aa301"),
    Package () {
      Package () { "compatible", "rockchip,rk3588-dw-hdmi-qp" }
    }
  })
}

//
// Embedded DisplayPort controllers.
//
Device (EDP0) {
  Name (_HID, "PRP0001")
  Name (_UID, 0)
  Method (_STA, 0, NotSerialized) {
    If (AGOP) {
      Return (Zero)
    }

    Return (0x0F)
  }

  Name (_CRS, ResourceTemplate () {
    Memory32Fixed (ReadWrite, 0xFDEC0000, 0x1000)
    Interrupt (ResourceConsumer, Level, ActiveHigh, Exclusive) { 195 }
  })

  Name (_DSD, Package () {
    ToUUID ("daffd814-6eba-4d8c-8a91-bc9bbf4aa301"),
    Package () {
      Package () { "compatible", "rockchip,rk3588-edp" }
    }
  })
}

Device (EDP1) {
  Name (_HID, "PRP0001")
  Name (_UID, 1)
  Method (_STA, 0, NotSerialized) {
    If (AGOP) {
      Return (Zero)
    }

    Return (0x0F)
  }

  Name (_CRS, ResourceTemplate () {
    Memory32Fixed (ReadWrite, 0xFDED0000, 0x1000)
    Interrupt (ResourceConsumer, Level, ActiveHigh, Exclusive) { 196 }
  })

  Name (_DSD, Package () {
    ToUUID ("daffd814-6eba-4d8c-8a91-bc9bbf4aa301"),
    Package () {
      Package () { "compatible", "rockchip,rk3588-edp" }
    }
  })
}

//
// HDMI/DP PHYs used by the RK3588 display pipeline.
//
Device (PHY0) {
  Name (_HID, "PRP0001")
  Name (_UID, 0)
  Method (_STA, 0, NotSerialized) {
    If (AGOP) {
      Return (Zero)
    }

    Return (0x0F)
  }

  Name (_CRS, ResourceTemplate () {
    Memory32Fixed (ReadWrite, 0xFED60000, 0x2000)
  })

  Name (_DSD, Package () {
    ToUUID ("daffd814-6eba-4d8c-8a91-bc9bbf4aa301"),
    Package () {
      Package () { "compatible", "rockchip,rk3588-hdptx-phy" }
    }
  })
}

Device (PHY1) {
  Name (_HID, "PRP0001")
  Name (_UID, 1)
  Method (_STA, 0, NotSerialized) {
    If (AGOP) {
      Return (Zero)
    }

    Return (0x0F)
  }

  Name (_CRS, ResourceTemplate () {
    Memory32Fixed (ReadWrite, 0xFED70000, 0x2000)
  })

  Name (_DSD, Package () {
    ToUUID ("daffd814-6eba-4d8c-8a91-bc9bbf4aa301"),
    Package () {
      Package () { "compatible", "rockchip,rk3588-hdptx-phy" }
    }
  })
}

//
// Logical display-subsystem node, matching the FDT node disabled by
// FdtFixupVopDevices.
//
Device (DSYS) {
  Name (_HID, "PRP0001")
  Name (_UID, 0)
  Method (_STA, 0, NotSerialized) {
    If (AGOP) {
      Return (Zero)
    }

    Return (0x0F)
  }

  Name (_DSD, Package () {
    ToUUID ("daffd814-6eba-4d8c-8a91-bc9bbf4aa301"),
    Package () {
      Package () { "compatible", "rockchip,display-subsystem" }
    }
  })
}
