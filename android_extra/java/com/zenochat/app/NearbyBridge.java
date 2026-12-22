package com.zenochat.app;

import android.content.Context;

import com.google.android.gms.nearby.Nearby;
import com.google.android.gms.nearby.connection.AdvertisingOptions;
import com.google.android.gms.nearby.connection.ConnectionInfo;
import com.google.android.gms.nearby.connection.ConnectionLifecycleCallback;
import com.google.android.gms.nearby.connection.ConnectionResolution;
import com.google.android.gms.nearby.connection.ConnectionsClient;
import com.google.android.gms.nearby.connection.DiscoveredEndpointInfo;
import com.google.android.gms.nearby.connection.DiscoveryOptions;
import com.google.android.gms.nearby.connection.EndpointDiscoveryCallback;
import com.google.android.gms.nearby.connection.Payload;
import com.google.android.gms.nearby.connection.PayloadCallback;
import com.google.android.gms.nearby.connection.PayloadTransferUpdate;
import com.google.android.gms.nearby.connection.Strategy;

import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.Random;
import java.util.Set;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.ConcurrentLinkedQueue;

/** مراسلة قريبة بلا إنترنت (Nearby Connections: بلوتوث + Wi-Fi مباشر). تُستدعى من GDScript عبر JavaClassWrapper. */
public final class NearbyBridge {
    static final String SERVICE = "com.zenochat.app.near";
    static final String SEP = "\u001f";
    static ConnectionsClient client;
    static String tag = "";
    static final ConcurrentLinkedQueue<String> events = new ConcurrentLinkedQueue<>();
    static final ConcurrentHashMap<String, String> names = new ConcurrentHashMap<>();
    static final ConcurrentHashMap<String, String> peers = new ConcurrentHashMap<>();
    static final Set<String> pending = ConcurrentHashMap.newKeySet();

    private NearbyBridge() {}

    static String shown(String t) {
        int i = t.indexOf('\u0001');
        return i > 0 ? t.substring(0, i) : t;
    }

    static final PayloadCallback payloads = new PayloadCallback() {
        @Override public void onPayloadReceived(String id, Payload p) {
            if (p.getType() == Payload.Type.BYTES && p.asBytes() != null) {
                events.add("msg" + SEP + id + SEP + new String(p.asBytes(), StandardCharsets.UTF_8));
            }
        }
        @Override public void onPayloadTransferUpdate(String id, PayloadTransferUpdate u) {}
    };

    static final ConnectionLifecycleCallback lifecycle = new ConnectionLifecycleCallback() {
        @Override public void onConnectionInitiated(String id, ConnectionInfo info) {
            names.put(id, shown(info.getEndpointName()));
            client.acceptConnection(id, payloads);
        }
        @Override public void onConnectionResult(String id, ConnectionResolution r) {
            pending.remove(id);
            if (r.getStatus().isSuccess()) {
                String n = names.get(id);
                peers.put(id, n == null ? "?" : n);
                events.add("up" + SEP + id + SEP + (n == null ? "?" : n));
            }
        }
        @Override public void onDisconnected(String id) {
            peers.remove(id);
            events.add("down" + SEP + id);
        }
    };

    static final EndpointDiscoveryCallback discovery = new EndpointDiscoveryCallback() {
        @Override public void onEndpointFound(String id, DiscoveredEndpointInfo info) {
            if (client == null || peers.containsKey(id) || !pending.add(id)) return;
            // يبدأ الطلب جهاز واحد فقط (الأصغر وسماً) لتفادي التصادم
            if (tag.compareTo(info.getEndpointName()) < 0) {
                client.requestConnection(tag, id, lifecycle).addOnFailureListener(e -> pending.remove(id));
            } else {
                pending.remove(id);
            }
        }
        @Override public void onEndpointLost(String id) { pending.remove(id); }
    };

    public static boolean start(String name) {
        Context c = ZenoBridge.ctx();
        if (c == null) return false;
        try {
            stop();
            client = Nearby.getConnectionsClient(c);
            tag = name.replace('\u0001', ' ') + "\u0001" + Integer.toString(new Random().nextInt(0xFFFFFF), 36);
            client.startAdvertising(tag, SERVICE, lifecycle,
                    new AdvertisingOptions.Builder().setStrategy(Strategy.P2P_CLUSTER).build())
                    .addOnFailureListener(e -> events.add("err" + SEP + "adv:" + e.getMessage()));
            client.startDiscovery(SERVICE, discovery,
                    new DiscoveryOptions.Builder().setStrategy(Strategy.P2P_CLUSTER).build())
                    .addOnFailureListener(e -> events.add("err" + SEP + "dis:" + e.getMessage()));
            return true;
        } catch (Throwable t) {
            events.add("err" + SEP + String.valueOf(t));
            return false;
        }
    }

    public static void stop() {
        try {
            if (client != null) {
                client.stopAdvertising();
                client.stopDiscovery();
                client.stopAllEndpoints();
            }
        } catch (Throwable ignored) {}
        client = null;
        peers.clear();
        pending.clear();
        names.clear();
    }

    /** يرجع الحدث التالي أو "" (up|id|name، down|id، msg|id|json، err|text). */
    public static String poll() {
        String e = events.poll();
        return e == null ? "" : e;
    }

    public static int count() { return peers.size(); }

    public static boolean sendTo(String id, String data) {
        if (client == null || !peers.containsKey(id)) return false;
        client.sendPayload(id, Payload.fromBytes(data.getBytes(StandardCharsets.UTF_8)));
        return true;
    }

    public static int sendAll(String data, String exceptId) {
        if (client == null) return 0;
        ArrayList<String> to = new ArrayList<>();
        for (String id : peers.keySet()) if (!id.equals(exceptId)) to.add(id);
        if (to.isEmpty()) return 0;
        client.sendPayload(to, Payload.fromBytes(data.getBytes(StandardCharsets.UTF_8)));
        return to.size();
    }
}
