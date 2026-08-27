import { render, screen } from "@testing-library/react";
import { describe, expect, it } from "vitest";

import Home from "./page";

describe("Home", () => {
  it("describes the foundation milestone", () => {
    render(<Home />);

    expect(
      screen.getByRole("heading", {
        level: 1,
        name: "Carbon reporting built on auditable evidence.",
      }),
    ).toBeInTheDocument();
    expect(screen.getByText("Milestone M0")).toBeInTheDocument();
  });
});
