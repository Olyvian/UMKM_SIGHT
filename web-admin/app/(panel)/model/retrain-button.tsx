"use client";

import { useState, useTransition } from "react";
import { RefreshCw } from "lucide-react";
import { latihUlangModel } from "./actions";

export function RetrainModelButton() {
  const [isPending, startTransition] = useTransition();
  const [feedback, setFeedback] = useState<{ ok: boolean; message: string } | null>(null);

  function handleTrain() {
    setFeedback(null);
    startTransition(async () => {
      const res = await latihUlangModel();
      setFeedback(res);
    });
  }

  return (
    <div className="flex flex-col items-end gap-2">
      <button
        type="button"
        onClick={handleTrain}
        disabled={isPending}
        className="inline-flex items-center gap-2 rounded-lg bg-primary px-4 py-2 text-xs font-semibold text-white transition hover:opacity-90 disabled:opacity-50"
      >
        <RefreshCw className={`h-3.5 w-3.5 ${isPending ? "animate-spin" : ""}`} />
        {isPending ? "Melatih Ulang..." : "Latih Ulang Model"}
      </button>
      {feedback && (
        <p
          className={`max-w-md rounded-lg px-3 py-1.5 text-xs font-medium ${
            feedback.ok ? "bg-success-bg text-success" : "bg-danger-bg text-danger"
          }`}
        >
          {feedback.message}
        </p>
      )}
    </div>
  );
}
