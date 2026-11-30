// TADAYO_PUSH_ACCOUNTS, the Supabase Auth user ids whose sign-ins the reveal push may reach on `dev`
// (./push.ts, pushAccountsFor; docs/plans/api-b2-push-accounts.md, section 1): one to six UUIDs, separated by commas,
// kept in lower case as Postgres prints a `uuid`; anything else refused with a message that holds none of the value,
// which names the founder's accounts.

import { randomUUID } from "node:crypto";
import { Fault } from "@tadayo/domain/fault";
import { describe, expect, it } from "vitest";
import { PUSH_ACCOUNTS_MAX, pushAccountsFor } from "./push.ts";

const ONE = "0b5c7c3e-9f1a-4d2b-8e6f-1a2b3c4d5e6f";
const TWO = "f0e1d2c3-b4a5-4697-8879-6a5b4c3d2e1f";

describe("TADAYO_PUSH_ACCOUNTS (pushAccountsFor)", () => {
  it("takes one id, or several separated by commas with spaces around each, in lower case", () => {
    expect([...pushAccountsFor(ONE)]).toEqual([ONE]);
    expect([...pushAccountsFor(`${ONE},${TWO}`)]).toEqual([ONE, TWO]);
    expect([...pushAccountsFor(` ${ONE} ,  ${TWO}\n`)]).toEqual([ONE, TWO]);
    // As Supabase's dashboard or a copy may show it: the case doesn't matter, and Postgres prints a uuid in lower case.
    expect([...pushAccountsFor(ONE.toUpperCase())]).toEqual([ONE]);
    expect([...pushAccountsFor(`${ONE},${ONE.toUpperCase()}`)]).toEqual([ONE]);
  });

  it("takes as many as a club holds, six, and no more", () => {
    const six = Array.from({ length: PUSH_ACCOUNTS_MAX }, () => randomUUID());
    expect(PUSH_ACCOUNTS_MAX).toBe(6);
    expect(pushAccountsFor(six.join(",")).size).toBe(6);
    expect(() => pushAccountsFor([...six, randomUUID()].join(","))).toThrow(
      /^worker: TADAYO_PUSH_ACCOUNTS lists one to six Supabase Auth user ids, separated by commas$/,
    );
  });

  it("refuses a value that isn't set, empty or only spaces, saying it isn't set", () => {
    for (const value of [undefined, "", "   ", "\n"]) {
      expect(() => pushAccountsFor(value), JSON.stringify(value)).toThrow(
        /^worker: TADAYO_PUSH_ACCOUNTS isn't set: with apns, the reveal push reaches only the Supabase Auth user ids it lists$/,
      );
    }
  });

  it("refuses anything but UUIDs separated by commas, and no refusal holds the value", () => {
    const marker = "a1b2c3d4e5f6";
    for (const value of [
      ",",
      `${ONE},`,
      `,${ONE}`,
      `${ONE},,${TWO}`,
      `${ONE};${TWO}`,
      `${ONE} ${TWO}`,
      `{${ONE}}`,
      ONE.replaceAll("-", ""),
      `${ONE.slice(0, -1)}g`,
      `${ONE}0`,
      `urn:uuid:${ONE}`,
      `usr_${marker}`,
      `${marker}@example.com`,
    ]) {
      let thrown: unknown;
      try {
        pushAccountsFor(value);
      } catch (error) {
        thrown = error;
      }
      expect(thrown, value).toBeInstanceOf(Fault);
      const message = (thrown as Error).message;
      expect(message, value).toBe(
        "worker: TADAYO_PUSH_ACCOUNTS lists one to six Supabase Auth user ids, separated by commas",
      );
      expect(message).not.toContain(ONE.slice(0, 8));
      expect(message).not.toContain(marker);
    }
  });
});
