#!/bin/bash
# Setup OddsJam Africa Arb Project and push to GitHub

# ---- CONFIG ----
REPO_URL="https://github.com/your-username/oddsjam-africa-arb.git"

# ---- PROJECT ----
mkdir oddsjam-africa-arb
cd oddsjam-africa-arb

# Write package.json
cat > package.json <<'EOF'
{
  "name": "oddsjam-africa-arb",
  "version": "1.0.0",
  "main": "node_modules/expo/AppEntry.js",
  "scripts": {
    "start": "expo start",
    "android": "expo start --android",
    "ios": "expo start --ios",
    "web": "expo start --web"
  },
  "dependencies": {
    "expo": "~51.0.0",
    "expo-notifications": "~0.28.0",
    "react": "18.2.0",
    "react-dom": "18.2.0",
    "react-native": "0.73.0",
    "react-native-web": "~0.19.0"
  }
}
EOF

# app.json
mkdir assets
cat > app.json <<'EOF'
{
  "expo": {
    "name": "OddsJam Africa Arb",
    "slug": "oddsjam-africa-arb",
    "version": "1.0.0",
    "orientation": "portrait",
    "icon": "./assets/icon.png",
    "userInterfaceStyle": "light",
    "splash": {
      "image": "./assets/splash.png",
      "resizeMode": "contain",
      "backgroundColor": "#ffffff"
    },
    "updates": {
      "fallbackToCacheTimeout": 0
    },
    "assetBundlePatterns": ["**/*"],
    "ios": { "supportsTablet": true },
    "android": {
      "adaptiveIcon": {
        "foregroundImage": "./assets/adaptive-icon.png",
        "backgroundColor": "#ffffff"
      },
      "package": "com.yourname.oddsjamafricaarb"
    },
    "web": { "favicon": "./assets/favicon.png" }
  }
}
EOF

# babel config
cat > babel.config.js <<'EOF'
module.exports = function(api) {
  api.cache(true);
  return { presets: ['babel-preset-expo'] };
};
EOF

# src folder
mkdir -p src/screens
cat > src/config.js <<'EOF'
export const ODDS_API_KEY = "YOUR_API_KEY"; // from the-odds-api.com
export const SPORTS = ["soccer", "tennis", "cricket"];
export const ARB_ALERT_THRESHOLD = 1.5;

export const AFRICAN_BOOKS = [
  "Betway", "Hollywoodbets", "1xBet", "FevBet", "10Bet",
  "Interbet", "Betfred", "EasyBet"
];
EOF

cat > src/api.js <<'EOF'
import { ODDS_API_KEY, AFRICAN_BOOKS } from "./config";
const API_BASE = "https://api.the-odds-api.com/v4";

export async function fetchOdds(sport) {
  const url = `${API_BASE}/sports/${sport}/odds/?apiKey=${ODDS_API_KEY}&regions=eu,us,uk&markets=h2h&oddsFormat=decimal`;
  const res = await fetch(url);
  const data = await res.json();

  return data.map(evt => ({
    id: evt.id,
    sport: sport,
    commence_time: evt.commence_time,
    teams: evt.bookmakers?.[0]?.markets?.[0]?.outcomes?.map(o => o.name) || [],
    books: evt.bookmakers
      .filter(bm => AFRICAN_BOOKS.includes(bm.title))
      .map(bm => ({
        book: bm.title,
        o: bm.markets[0].outcomes.map(o => Number(o.price))
      }))
  }));
}
EOF

cat > src/arb.js <<'EOF'
export function findArbitrage(events) {
  let arbs = [];
  events.forEach(evt => {
    if (evt.books.length < 2) return;
    const outcomes = evt.teams.length;
    for (let i = 0; i < evt.books.length; i++) {
      for (let j = i + 1; j < evt.books.length; j++) {
        const b1 = evt.books[i], b2 = evt.books[j];
        if (b1.o.length !== outcomes || b2.o.length !== outcomes) continue;
        let invSum = 0, picks = [];
        for (let k = 0; k < outcomes; k++) {
          const best = b1.o[k] > b2.o[k]
            ? { book: b1.book, odd: b1.o[k] }
            : { book: b2.book, odd: b2.o[k] };
          invSum += 1 / best.odd;
          picks.push(best);
        }
        if (invSum < 1) {
          const profit = (1 - invSum) * 100;
          arbs.push({ evt, profit, picks });
        }
      }
    }
  });
  return arbs.sort((a, b) => b.profit - a.profit);
}
EOF

cat > src/notifications.js <<'EOF'
import * as Notifications from "expo-notifications";
export async function sendArbNotification(arb) {
  await Notifications.scheduleNotificationAsync({
    content: {
      title: "Arbitrage Found!",
      body: `Profit: ${arb.profit.toFixed(2)}% on ${arb.evt.teams.join(" vs ")}`
    },
    trigger: null
  });
}
EOF

cat > src/screens/HomeScreen.js <<'EOF'
import React, { useEffect, useState } from "react";
import { View, Text, FlatList, Button } from "react-native";
import { fetchOdds } from "../api";
import { findArbitrage } from "../arb";
import { sendArbNotification } from "../notifications";
import { SPORTS, ARB_ALERT_THRESHOLD } from "../config";

export default function HomeScreen() {
  const [arbs, setArbs] = useState([]);
  async function load() {
    let allEvents = [];
    for (let sport of SPORTS) {
      const events = await fetchOdds(sport);
      allEvents = [...allEvents, ...events];
    }
    const found = findArbitrage(allEvents);
    setArbs(found);
    found.forEach(arb => {
      if (arb.profit >= ARB_ALERT_THRESHOLD) sendArbNotification(arb);
    });
  }
  useEffect(() => { load(); }, []);
  return (
    <View style={{ flex: 1, padding: 20 }}>
      <Button title="Refresh" onPress={load} />
      <FlatList
        data={arbs}
        keyExtractor={(item, idx) => idx.toString()}
        renderItem={({ item }) => (
          <View style={{ margin: 10, padding: 10, backgroundColor: "#eee", borderRadius: 10 }}>
            <Text>{item.evt.teams.join(" vs ")}</Text>
            <Text>Profit: {item.profit.toFixed(2)}%</Text>
            {item.picks.map((p, i) => (
              <Text key={i}>{p.book}: {p.odd}</Text>
            ))}
          </View>
        )}
      />
    </View>
  );
}
EOF

# ---- GIT ----
git init
git add .
git commit -m "Initial commit: OddsJam Africa Arb"
git branch -M main
git remote add origin "$REPO_URL"
git push -u origin main
