import { describe, expect, it } from "vitest";

import { actionFailure, actionSuccess } from "./action-result";

describe("ActionResult", () => {
  it("creates a successful result without widening the payload", () => {
    expect(actionSuccess({ identifier: "record-1" })).toEqual({
      ok: true,
      data: { identifier: "record-1" },
    });
  });

  it("creates a safe failure contract", () => {
    expect(
      actionFailure({
        code: "VALIDATION_FAILED",
        message: "Review the highlighted values.",
        correlationId: "test-correlation-id",
      }),
    ).toEqual({
      ok: false,
      error: {
        code: "VALIDATION_FAILED",
        message: "Review the highlighted values.",
        correlationId: "test-correlation-id",
      },
    });
  });
});
