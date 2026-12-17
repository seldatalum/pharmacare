const forms = ['Tablet', 'Kapsül', 'Şurup', 'Damla', 'Merhem', 'Sprey', 'Enjeksiyon', 'Jel', 'Krem'];
async function suggestForm(name, env = process.env, request = fetch) {
  if (!env.GROQ_API_KEY) return null;
  const response = await request('https://api.groq.com/openai/v1/chat/completions', {
    method: 'POST', signal: AbortSignal.timeout(10000),
    headers: { Authorization: 'Bearer ' + env.GROQ_API_KEY, 'Content-Type': 'application/json' },
    body: JSON.stringify({
      model: env.GROQ_MODEL || 'llama-3.1-8b-instant', temperature: 0,
      messages: [
        { role: 'system', content: 'Yalnızca ürün adında açıkça belirtilen formu döndür. Seçenekler: ' + forms.join(', ') + '. Belirsizse ? yaz.' },
        { role: 'user', content: name }
      ]
    })
  });
  if (!response.ok) throw new Error('Groq request failed');
  const form = (await response.json()).choices?.[0]?.message?.content?.trim();
  return forms.includes(form) ? form : null;
}
module.exports = { suggestForm };
