{
  "name": "whatsapp-pro-bot",
  "version": "2.0.0",
  "main": "index.js",
  "type": "module",
  "scripts": {
    "start": "node index.js"
  },
  "dependencies": {
    "axios": "^1.6.0",
    "express": "^4.18.2",
    "body-parser": "^1.20.2",
    "dotenv": "^16.3.1",
    "openai": "^4.29.1"
  }
}
import express from "express";
import axios from "axios";
import bodyParser from "body-parser";
import dotenv from "dotenv";
import OpenAI from "openai";

dotenv.config();

const app = express();
app.use(bodyParser.json());

const token = process.env.WHATSAPP_TOKEN;
const phone_id = process.env.PHONE_NUMBER_ID;
const VERIFY_TOKEN = process.env.VERIFY_TOKEN;

const client = new OpenAI({
  apiKey: process.env.OPENAI_API_KEY
});

// -------------------------
// Webhook Verification
// -------------------------
app.get("/webhook", (req, res) => {
  const mode = req.query["hub.mode"];
  const challenge = req.query["hub.challenge"];
  const verifyToken = req.query["hub.verify_token"];

  if (mode === "subscribe" && verifyToken === VERIFY_TOKEN) {
    return res.status(200).send(challenge);
  }
  res.sendStatus(403);
});

// -------------------------
// Receive WhatsApp Messages
// -------------------------
app.post("/webhook", async (req, res) => {
  try {
    const msg = req.body.entry?.[0].changes?.[0].value?.messages?.[0];

    if (!msg) return res.sendStatus(200);

    const from = msg.from;

    // MENU BUTTON RESPONSE
    if (msg.button) {
      return handleButtonReply(from, msg.button.payload);
    }

    // TEXT MESSAGE
    if (msg.text) {
      const text = msg.text.body.toLowerCase();

      if (text === "menu") return sendMainMenu(from);
      if (text === "hi" || text === "hello") return sendWelcome(from);

      // AI Response
      return sendAIResponse(from, text);
    }

    res.sendStatus(200);

  } catch (err) {
    console.error(err);
    res.sendStatus(500);
  }
});

// -------------------------
// Handle Button Click
// -------------------------
async function handleButtonReply(to, payload) {
  if (payload === "GET_PLANS") return sendPlans(to);
  if (payload === "GET_SUPPORT") return sendSupport(to);
  if (payload === "GET_VIDEO") return sendVideo(to);
}

// -------------------------
// Main Menu
// -------------------------
async function sendMainMenu(to) {
  return sendButtonMessage(to, "Choose an option:", [
    { id: "GET_PLANS", title: "📦 Pricing Plans" },
    { id: "GET_SUPPORT", title: "🛠️ Support" },
    { id: "GET_VIDEO", title: "🎥 Send Demo Video" }
  ]);
}

// -------------------------
// Welcome Message
// -------------------------
async function sendWelcome(to) {
  await sendText(to, "👋 Hello! Welcome to our WhatsApp AI Service.");
  return sendMainMenu(to);
}

// -------------------------
// Button Message
// -------------------------
async function sendButtonMessage(to, text, buttons) {
  await axios({
    method: "POST",
    url: `https://graph.facebook.com/v18.0/${phone_id}/messages`,
    headers: {
      Authorization: `Bearer ${token}`,
      "Content-Type": "application/json"
    },
    data: {
      messaging_product: "whatsapp",
      to,
      type: "interactive",
      interactive: {
        type: "button",
        body: { text },
        action: { buttons: buttons.map(btn => ({
          type: "reply",
          reply: { id: btn.id, title: btn.title }
        })) }
      }
    }
  });
}

// -------------------------
// AI Response (OpenAI)
// -------------------------
async function sendAIResponse(to, text) {
  try {
    const reply = await client.chat.completions.create({
      model: "gpt-4o-mini",
      messages: [
        { role: "system", content: "You are a WhatsApp Assistant." },
        { role: "user", content: text }
      ]
    });

    const aiMessage = reply.choices[0].message.content;
    return sendText(to, aiMessage);
  } catch (err) {
    console.error(err);
    return sendText(to, "AI error, try later!");
  }
}

// -------------------------
// Send Text Message
// -------------------------
async function sendText(to, message) {
  await axios({
    method: "POST",
    url: `https://graph.facebook.com/v18.0/${phone_id}/messages`,
    headers: {
      Authorization: `Bearer ${token}`,
      "Content-Type": "application/json"
    },
    data: {
      messaging_product: "whatsapp",
      to,
      text: { body: message }
    }
  });
}

// -------------------------
// Plans Message
// -------------------------
async function sendPlans(to) {
  return sendText(
    to,
    "💰 *Our Pricing Plans*\n\n" +
    "⭐ Basic – ₹499/month\n" +
    "🔥 Pro – ₹999/month\n" +
    "🚀 Agency – ₹1999/month\n\n" +
    "Reply *support* to talk to an agent."
  );
}

// -------------------------
// Support Message
// -------------------------
async function sendSupport(to) {
  return sendText(to, "🛠️ Support Team will contact you shortly.");
}

// -------------------------
// Media Message (Video)
// -------------------------
async function sendVideo(to) {
  await axios({
    method: "POST",
    url: `https://graph.facebook.com/v18.0/${phone_id}/messages`,
    headers: {
      Authorization: `Bearer ${token}`,
      "Content-Type": "application/json"
    },
    data: {
      messaging_product: "whatsapp",
      to,
      type: "video",
      video: {
        link: "https://your-video-link.com/demo.mp4"
      }
    }
  });
}

// -------------------------
app.listen(3000, () => console.log("🔥 PRO Bot running on 3000"));
