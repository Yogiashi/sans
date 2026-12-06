import { RouterProvider, createMemoryHistory } from "@tanstack/react-router";
import { render, screen } from "@testing-library/react";
import { expect, test } from "vitest";

import { createAppRouter } from "@/router";

test("トップページにアプリの名前が出る", async () => {
  const router = createAppRouter(
    createMemoryHistory({ initialEntries: ["/"] }),
  );

  render(<RouterProvider router={router} />);

  expect(
    await screen.findByRole("heading", { name: "sans" }),
  ).toBeInTheDocument();
});
