// For the test alone (signal.test.ts, as a Worker): the same rooms, which tell how often one was built and how many frames woke one. Asked for that, no room is woken: it stands beside them
import worker, { Room as One } from "./signal.ts";
let built = 0, woken = 0;
type Args = ConstructorParameters<typeof One>;
export class Room extends One {
  constructor(...a: Args) { super(...a); built++; }
  override webSocketMessage(...a: Parameters<One["webSocketMessage"]>) { woken++; return super.webSocketMessage(...a); }
}
export default { fetch(req: Request, env: never) { return new URL(req.url).pathname === "/built" ? new Response(`${built} ${woken}`) : (worker as { fetch(r: Request, e: never): Promise<Response> }).fetch(req, env); } };
