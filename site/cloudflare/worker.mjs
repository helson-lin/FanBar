// Share the existing HTTP rules while both hosting providers remain available.
import rules from "../vercel.json" with { type: "json" };

function matches(rule, pathname, request) {
  return (rule.source === "/(.*)" || rule.source === pathname)
    && (rule.has ?? []).every((condition) => {
      if (condition.type !== "header") throw new Error("Unsupported HTTP rule condition");
      const value = request.headers.get(condition.key);
      return value !== null && new RegExp(`^(?:${condition.value})$`).test(value);
    });
}

function varyOn(response, value) {
  const values = new Set((response.headers.get("Vary") ?? "").split(",").map((item) => item.trim()).filter(Boolean));
  if (![...values].some((item) => item.toLowerCase() === value.toLowerCase())) values.add(value);
  response.headers.set("Vary", [...values].join(", "));
}

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    if (url.hostname === "www.getfanbar.com") {
      url.hostname = "getfanbar.com";
      url.protocol = "https:";
      return new Response(null, {
        status: 308,
        headers: { Location: url.href, "Content-Signal": "ai-train=no, search=yes, ai-input=yes" },
      });
    }
    const pathname = url.pathname;
    const redirect = rules.redirects.find((rule) => matches(rule, pathname, request));
    if (redirect) {
      url.pathname = redirect.destination;
      return new Response(null, {
        status: redirect.permanent ? 308 : 307,
        headers: { Location: url.href, "Content-Signal": "ai-train=no, search=yes, ai-input=yes" },
      });
    }

    const rewrite = rules.rewrites.find((rule) => matches(rule, pathname, request));
    if (rewrite && (request.method === "GET" || request.method === "HEAD")) {
      url.pathname = rewrite.destination;
    }
    const asset = await env.ASSETS.fetch(new Request(url, request));
    const response = new Response(asset.body, asset);

    // Destination metadata describes the file; source metadata describes its public URL.
    for (const path of new Set([url.pathname, pathname])) {
      for (const rule of rules.headers) {
        if (!matches(rule, path, request)) continue;
        for (const { key, value } of rule.headers) {
          if (key.toLowerCase() === "vary") {
            varyOn(response, value);
          } else {
            response.headers.set(key, value);
          }
        }
      }
    }
    if (rules.rewrites.some((rule) => rule.source === pathname)) varyOn(response, "Accept");
    return response;
  },
};
