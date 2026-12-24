package com.rsm.starrun.billing;

import android.app.Activity;
import androidx.annotation.NonNull;
import com.android.billingclient.api.*;
import java.util.Collections;
import java.util.concurrent.ConcurrentLinkedQueue;
import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.UsedByGodot;

// Only the Play client can emit an ownership event. Never grant from a UI action.
public final class StarRunBilling extends GodotPlugin {
    private static final String SKU = "remove_ads";
    private final ConcurrentLinkedQueue<String> events = new ConcurrentLinkedQueue<>();
    private BillingClient client;
    private ProductDetails product;
    private String offer;
    private boolean connecting;
    private int generation;

    public StarRunBilling(Godot godot) { super(godot); }
    @NonNull @Override public String getPluginName() { return "StarRunBilling"; }
    @UsedByGodot public String nextEvent() {
        String event = events.poll();
        return event == null ? "" : event;
    }
    private boolean ok(BillingResult result) {
        return result.getResponseCode() == BillingClient.BillingResponseCode.OK;
    }
    @UsedByGodot public void refresh() {
        Activity activity = getActivity();
        if (activity == null) { events.add("offline"); return; }
        activity.runOnUiThread(() -> {
            if (connecting) return;
            if (client == null) {
                client = BillingClient.newBuilder(activity)
                    .setListener((result, purchases) -> {
                        if (ok(result) || result.getResponseCode() == BillingClient.BillingResponseCode.ITEM_ALREADY_OWNED) {
                            recover();
                        } else {
                            events.add(result.getResponseCode() == BillingClient.BillingResponseCode.USER_CANCELED ? "cancel" : "error");
                        }
                    })
                    .enablePendingPurchases(PendingPurchasesParams.newBuilder().enableOneTimeProducts().build())
                    .enableAutoServiceReconnection().build();
            }
            if (client.isReady()) { loadCatalog(); return; }
            connecting = true;
            client.startConnection(new BillingClientStateListener() {
                @Override public void onBillingSetupFinished(@NonNull BillingResult result) {
                    connecting = false;
                    if (ok(result)) loadCatalog();
                    else events.add("offline");
                }
                @Override public void onBillingServiceDisconnected() {
                    connecting = false;
                    events.add("offline");
                }
            });
        });
    }
    private void loadCatalog() {
        recover();
        QueryProductDetailsParams.Product item = QueryProductDetailsParams.Product.newBuilder()
            .setProductId(SKU).setProductType(BillingClient.ProductType.INAPP).build();
        client.queryProductDetailsAsync(QueryProductDetailsParams.newBuilder()
            .setProductList(Collections.singletonList(item)).build(), (result, response) -> {
                if (ok(result)) for (ProductDetails p : response.getProductDetailsList()) {
                    if (!SKU.equals(p.getProductId())) continue;
                    ProductDetails.OneTimePurchaseOfferDetails details = p.getOneTimePurchaseOfferDetails();
                    if (details == null) continue;
                    product = p;
                    offer = details.getOfferToken();
                    events.add("price:" + details.getFormattedPrice());
                    return;
                }
                events.add("unavailable");
            });
    }
    private void recover() {
        final int request = ++generation;
        client.queryPurchasesAsync(QueryPurchasesParams.newBuilder()
            .setProductType(BillingClient.ProductType.INAPP).build(), (result, purchases) -> {
                if (request != generation) return;
                if (!ok(result)) { events.add("offline"); return; }
                for (Purchase p : purchases) {
                    if (!"com.rsm.starrun".equals(p.getPackageName()) || !p.getProducts().contains(SKU)) continue;
                    if (p.getPurchaseState() == Purchase.PurchaseState.PURCHASED) {
                        events.add("owned:" + (p.isAcknowledged() ? "" : p.getPurchaseToken()));
                    } else events.add("pending");
                    return;
                }
                events.add("absent");
            });
    }
    @UsedByGodot public void checkout() {
        Activity activity = getActivity();
        if (activity == null) { events.add("offline"); return; }
        activity.runOnUiThread(() -> {
            if (product == null || client == null) { events.add("offline"); return; }
            BillingFlowParams.ProductDetailsParams.Builder item =
                BillingFlowParams.ProductDetailsParams.newBuilder().setProductDetails(product);
            if (offer != null && !offer.isEmpty()) item.setOfferToken(offer);
            BillingResult result = client.launchBillingFlow(activity, BillingFlowParams.newBuilder()
                .setProductDetailsParamsList(Collections.singletonList(item.build())).build());
            if (!ok(result)) events.add("error");
        });
    }
    @UsedByGodot public void acknowledge(String token) {
        if (client == null || token.isEmpty()) return;
        client.acknowledgePurchase(AcknowledgePurchaseParams.newBuilder().setPurchaseToken(token).build(),
            result -> { if (!ok(result)) events.add("retry"); });
    }
    @Override public void onMainDestroy() {
        if (client != null) client.endConnection();
        client = null;
        super.onMainDestroy();
    }
}
