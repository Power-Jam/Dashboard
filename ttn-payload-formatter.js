// Paste into the TTN console: your application > Payload formatters > Uplink >
// Formatter type "Custom Javascript formatter", then Save.
//
// mqttdashboard only shows uplinks that contain a decoded_payload object, so a formatter is required.
// This one fits the current test device, which sends the text "TEST".
// Replace it with a real decoder once the device sends sensor values as bytes.
function decodeUplink(input) {
  var text = String.fromCharCode.apply(null, input.bytes);
  return {
    data: {
      text: text,
      length: input.bytes.length
    }
  };
}
