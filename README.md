# arca-hal

Bare-metal (`--no-std` compatible, zero heap allocation) Embedded Hardware Abstraction Layer for Arca (`CR-09 / IOT-HAL`).

## Interfaces
- `DigitalOutput` (`set_high`, `set_low`)
- `DigitalInput` (`is_high`)
- `I2c` (`write_reg`, `read_u16_be`, `read_reg`)
- `Spi` (`transfer_byte`)
- `Uart` (`write_byte`, `read_byte`)
- `Delay` (`delay_ms`)

## Portable Drivers (`src/sensors.arca`)
- `Sht31Driver`: SHT31 temperature/humidity sensor reading in integer milli-units (zero float/libm dependency)
- `Bme280Driver`: BME280 chip ID & raw temperature readout over `interface I2c`

Compiles cleanly with `arca build --no-std --emit-c` producing freestanding C (`<stdint.h>`, `<stdbool.h>`, `<stddef.h>`, zero `malloc`).
