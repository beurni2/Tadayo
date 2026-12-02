// A TLS server offering only h2 and a client asking only http/1.1: the client's error code, as Node names it.
import tls from "node:tls";
import fs from "node:fs";
const dir = process.argv[2];
const server = tls.createServer({ key: fs.readFileSync(`${dir}/k.pem`), cert: fs.readFileSync(`${dir}/c.pem`), ALPNProtocols: ["h2"] });
server.on("tlsClientError", () => {});
server.listen(0, "127.0.0.1", () => {
  const socket = tls.connect({ port: server.address().port, host: "127.0.0.1", rejectUnauthorized: false, ALPNProtocols: ["http/1.1"] });
  socket.on("error", (error) => { console.log(process.version, error.code); server.close(); });
  socket.on("secureConnect", () => { console.log(process.version, "connected", socket.alpnProtocol); socket.end(); server.close(); });
});
