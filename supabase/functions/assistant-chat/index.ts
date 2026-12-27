import { clients, jsonHeaders } from "../_shared/album.ts";
import { assistantSystemPrompt, assistantUserPrompt } from "../_shared/assistant_prompt.ts";
import { AssistantMembershipError, verifyAssistantTripContext } from "../_shared/assistant_membership.ts";
import {
  assistantResponseSchema,
  AssistantValidationError,
  excerptMatchesDocument,
  extractActualWebSources,
  extractResponseText,
  parseAssistantRequest,
  providerCostUsd,
  sanitizeAssistantReply,
  type AssistantModelPrices,
  type AssistantRequest,
} from "../_shared/assistant_validation.ts";

const RESERVATION_USD = 0.05;
const MAX_BODY_BYTES = 80_000;
const PROVIDER_TIMEOUT_MS = 45_000;

class AssistantError extends Error {
  status: number;
  code: string;
  constructor(message: string, code: string, status: number) {
    super(message);
    this.status = status;
    this.code = code;
  }
}

function assistantModel(): string {
  return Deno.env.get("OPENAI_MODEL") || "gpt-6-luna";
}

/** Fail closed: without a configured price for the model, no request is reserved or sent. */
async function loadModelPrices(admin: any, model: string): Promise<AssistantModelPrices> {
  const unavailable = () => new AssistantError("Der Assistent ist vorübergehend nicht verfügbar.", "price_missing", 503);
  let row: Record<string, unknown> | null = null;
  try {
    const result = await admin
      .from("assistant_model_prices")
      .select("input_usd_per_million,output_usd_per_million,web_search_usd")
      .eq("model", model)
      .maybeSingle();
    if (result.error) throw unavailable();
    row = result.data && typeof result.data === "object" ? result.data as Record<string, unknown> : null;
  } catch {
    throw unavailable();
  }
  if (!row) throw unavailable();
  const prices = {
    input_usd_per_million: Number(row.input_usd_per_million),
    output_usd_per_million: Number(row.output_usd_per_million),
    web_search_usd: Number(row.web_search_usd),
  };
  if (!Object.values(prices).every((price) => Number.isFinite(price) && price >= 0)) throw unavailable();
  return prices;
}

function errorResponse(error: unknown): Response {
  if (error instanceof AssistantValidationError || error instanceof AssistantError || error instanceof AssistantMembershipError) {
    return new Response(JSON.stringify({ error: error.message, code: error.code }), {
      status: error.status,
      headers: jsonHeaders,
    });
  }
  if (error instanceof Response) {
    const status = error.status || 500;
    const code = status === 401 ? "unauthorized" : status === 403 ? "forbidden" : "request_error";
    return new Response(JSON.stringify({ error: status === 401 ? "Nicht angemeldet" : "Anfrage nicht zulässig.", code }), {
      status,
      headers: jsonHeaders,
    });
  }
  return new Response(JSON.stringify({ error: "Der Assistent ist vorübergehend nicht verfügbar.", code: "server_error" }), {
    status: 500,
    headers: jsonHeaders,
  });
}

function quotaError(code: string): AssistantError {
  if (code === "duplicate_request") return new AssistantError("Diese Anfrage wurde bereits verarbeitet.", code, 409);
  if (code === "rate_limit") return new AssistantError("Zu viele Anfragen in kurzer Zeit. Bitte später erneut versuchen.", code, 429);
  if (code === "monthly_limit" || code === "user_monthly_limit") {
    return new AssistantError("Das monatliche Assistentenlimit ist erreicht.", code, 429);
  }
  if (code === "solo_monthly_limit") {
    return new AssistantError("Ohne geteilte Reise ist das Monatslimit erreicht. Teile das Album, um weiterzufragen.", code, 429);
  }
  if (code === "disabled") return new AssistantError("Der Assistent ist vorübergehend pausiert.", code, 503);
  return new AssistantError("Der Assistent ist vorübergehend nicht verfügbar.", "quota_error", 503);
}

function quotaValues(value: unknown): { used_usd: number; limit_usd: number; remaining_requests: number } {
  if (!value || typeof value !== "object") throw new AssistantError("Nutzungsstatus nicht verfügbar.", "quota_error", 503);
  const row = value as Record<string, unknown>;
  const used = Number(row.used_usd);
  const limit = Number(row.limit_usd);
  const remaining = Number(row.remaining_requests);
  if (!Number.isFinite(used) || !Number.isFinite(limit) || !Number.isInteger(remaining)) {
    throw new AssistantError("Nutzungsstatus nicht verfügbar.", "quota_error", 503);
  }
  return { used_usd: Math.max(0, used), limit_usd: Math.max(0, limit), remaining_requests: Math.max(0, remaining) };
}

function providerRequestBody(request: AssistantRequest, model: string): Record<string, unknown> {
  const body: Record<string, unknown> = {
    model,
    input: [
      { role: "system", content: [{ type: "input_text", text: assistantSystemPrompt() }] },
      { role: "user", content: [{ type: "input_text", text: assistantUserPrompt(request) }] },
    ],
    reasoning: { effort: "low" },
    max_output_tokens: 2_000,
    store: false,
    text: {
      format: {
        type: "json_schema",
        name: "album_assistant_reply",
        strict: true,
        schema: assistantResponseSchema(request.protocol_version),
      },
    },
  };
  if (request.web_search) {
    body.tools = [{ type: "web_search" }];
    body.max_tool_calls = 2;
    body.include = ["web_search_call.action.sources"];
  }
  return body;
}

async function callProvider(
  request: AssistantRequest,
  requestSignal: AbortSignal,
  onPaidResponse?: () => void,
): Promise<{ reply: ReturnType<typeof sanitizeAssistantReply>; raw: unknown }> {
  const key = Deno.env.get("OPENAI_API_KEY");
  if (!key) throw new AssistantError("Der Assistent ist nicht eingerichtet.", "provider_unavailable", 503);
  const model = assistantModel();
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), PROVIDER_TIMEOUT_MS);
  const abortFromClient = () => controller.abort();
  requestSignal.addEventListener("abort", abortFromClient, { once: true });
  try {
    const response = await fetch("https://api.openai.com/v1/responses", {
      method: "POST",
      headers: { Authorization: `Bearer ${key}`, "Content-Type": "application/json" },
      body: JSON.stringify(providerRequestBody(request, model)),
      signal: controller.signal,
    });
    if (!response.ok) {
      if (response.status === 429) {
        let providerCode = "";
        try {
          const errorBody = await response.clone().json();
          providerCode = typeof errorBody?.error?.code === "string" ? errorBody.error.code : "";
        } catch {
          // Provider error bodies are intentionally not surfaced or logged.
        }
        if (providerCode === "credit_balance_exhausted" || providerCode === "insufficient_quota") {
          throw new AssistantError("Die Reisehilfe ist vorübergehend nicht verfügbar.", "billing_required", 503);
        }
      }
      throw new AssistantError("Der Assistent konnte die Anfrage nicht beantworten.", "provider_error", 502);
    }
    onPaidResponse?.();
    const raw = await response.json();
    const text = extractResponseText(raw);
    if (text.length === 0 || text.length > 50_000) throw new AssistantError("Ungültige Assistentenantwort.", "provider_invalid", 502);
    let decoded: unknown;
    try {
      decoded = JSON.parse(text);
    } catch {
      throw new AssistantError("Ungültige Assistentenantwort.", "provider_invalid", 502);
    }
    const reply = sanitizeAssistantReply(decoded, request, extractActualWebSources(raw));
    return { reply, raw };
  } catch (error) {
    if (error instanceof AssistantError) throw error;
    if (error instanceof AssistantValidationError) {
      console.warn(JSON.stringify({ event: "assistant_response_rejected", code: error.code, reason: error.message }));
      throw new AssistantError("Die Rechercheantwort konnte nicht zuverlässig geprüft werden. Bitte erneut versuchen.", "provider_invalid", 502);
    }
    if (error instanceof DOMException && error.name === "AbortError") {
      throw new AssistantError("Die Anfrage hat zu lange gedauert.", "timeout", 504);
    }
    throw new AssistantError("Der Assistent konnte die Anfrage nicht beantworten.", "provider_error", 502);
  } finally {
    clearTimeout(timer);
    requestSignal.removeEventListener("abort", abortFromClient);
  }
}

Deno.serve(async (request) => {
  if (request.method !== "POST") return new Response(null, { status: 405, headers: jsonHeaders });
  let admin: any;
  let requestData: AssistantRequest | null = null;
  let reserved = false;
  let providerSucceeded = false;
  let requestId: string | null = null;
  try {
    const auth = await clients(request);
    admin = auth.admin;
    if (Number(request.headers.get("content-length") || 0) > MAX_BODY_BYTES) {
      throw new AssistantError("Die Anfrage ist zu groß.", "request_too_large", 413);
    }
    const bytes = new Uint8Array(await request.arrayBuffer());
    if (bytes.byteLength > MAX_BODY_BYTES) throw new AssistantError("Die Anfrage ist zu groß.", "request_too_large", 413);
    let parsed: unknown;
    try {
      parsed = JSON.parse(new TextDecoder().decode(bytes));
    } catch {
      throw new AssistantValidationError("Ungültiges JSON");
    }
    requestData = parseAssistantRequest(parsed);
    requestId = requestData.request_id;
    await verifyAssistantTripContext(admin, auth.user.id, requestData);
    const prices = await loadModelPrices(admin, assistantModel());

    const reservation = await admin.rpc("assistant_reserve_usage", {
      p_user_id: auth.user.id,
      p_request_id: requestData.request_id,
      p_reservation_usd: RESERVATION_USD,
      p_has_trip: Boolean(requestData.trip_id),
    });
    if (reservation.error) throw new AssistantError("Nutzungsstatus nicht verfügbar.", "quota_error", 503);
    const reservationData = reservation.data as Record<string, unknown>;
    if (reservationData.ok !== true) throw quotaError(String(reservationData.code || "quota_error"));
    reserved = true;

    const provider = await callProvider(requestData, request.signal, () => {
      providerSucceeded = true;
    });
    const cost = providerCostUsd(provider.raw, prices);
    if (cost === null) {
      console.error(JSON.stringify({ event: "assistant_cost_missing", request_id: requestData.request_id }));
      throw new AssistantError("Ungültige Nutzungsdaten des Anbieters.", "provider_invalid", 502);
    }
    const reconciled = await admin.rpc("assistant_reconcile_usage", {
      p_request_id: requestData.request_id,
      p_succeeded: true,
      p_actual_usd: cost,
    });
    if (reconciled.error) {
      console.error(JSON.stringify({ event: "assistant_reconcile_failed", request_id: requestData.request_id, code: reconciled.error.code }));
      throw new AssistantError("Nutzungsstatus nicht verfügbar.", "quota_error", 503);
    }
    reserved = false;
    const usage = await admin.rpc("assistant_usage_status", { p_user_id: auth.user.id });
    if (usage.error) throw new AssistantError("Nutzungsstatus nicht verfügbar.", "quota_error", 503);
    provider.reply.usage = quotaValues(usage.data);
    return new Response(JSON.stringify(provider.reply), { headers: jsonHeaders });
  } catch (error) {
    if (reserved && !providerSucceeded && admin && requestId) {
      try {
        const rollback = await admin.rpc("assistant_reconcile_usage", {
          p_request_id: requestId,
          p_succeeded: false,
          p_actual_usd: null,
        });
        if (rollback?.error) {
          console.error(JSON.stringify({ event: "assistant_reconcile_rollback_failed", request_id: requestId, code: rollback.error.code }));
        }
      } catch (reconcileError) {
        console.error(JSON.stringify({
          event: "assistant_reconcile_rollback_exception",
          request_id: requestId,
          message: reconcileError instanceof Error ? reconcileError.message : String(reconcileError),
        }));
      }
    }
    return errorResponse(error);
  }
});
