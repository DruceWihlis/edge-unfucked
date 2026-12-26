# Varia test field

A separate data field, "Varia test": what does a real Varia (RearVue 820) tell a Connect IQ field, and does it obey? One raw page
with a button per light mode. Not part of `build-all`, `release` or the store; delete it when the questions are answered.

`make sideload-varia`, then add "Varia test" to a data page (1 field, full screen). `make demo-varia` builds it with a made-up light.

| Row | Question |
|---|---|
| NETWORK, LIGHT | Is the light there while the radar is paired over Bluetooth? |
| MODE and the buttons | Which numbers does it use for Solid, Peloton, Night Flash, Day Flash, Off and custom modes? Does it change when a button is tapped? |
| EDGE DECIDES | Does the light go back to the light settings of the Edge? |
| BATTERY | Does it send a status, a voltage, the time on? (The SDK has no percent.) |
| RADAR | Expected with secure Bluetooth: no cars. Over ANT+ others saw the speed as 0. |

Every change is also printed as a `VARIA ...` line; it lands in `GARMIN/Apps/LOGS/VariaTest.TXT` if that (empty) file exists.

Remove: `app/devices/edge1050/{varia.jungle,varia-demo.jungle,manifest-varia.xml,source/varia,resources/varia}`, the block in the
`Makefile` and this file.
