package io.flutter.plugins.inapppurchase

import android.content.Context
import com.android.billingclient.api.BillingClient
import com.android.billingclient.api.BillingResult
import com.android.billingclient.api.ProductDetailsResponseListener
import com.android.billingclient.api.QueryProductDetailsResult
import org.junit.Assert.*
import org.junit.Before
import org.junit.Test
import org.mockito.ArgumentMatchers.any
import org.mockito.Mockito.*

class SiteSnapBillingReplyTest {
    private lateinit var client: BillingClient
    private lateinit var handler: MethodCallHandlerImpl
    private lateinit var details: QueryProductDetailsResult
    private val listeners = mutableListOf<ProductDetailsResponseListener>()
    private val replies = mutableListOf<Result<PlatformProductDetailsResponse>>()
    private val products = listOf(PlatformQueryProduct("surveycam_pro", PlatformProductType.SUBS))

    @Before fun setUp() {
        client = mock(BillingClient::class.java)
        val context = mock(Context::class.java)
        val callbackApi = mock(InAppPurchaseCallbackApi::class.java)
        val factory = mock(BillingClientFactory::class.java)
        val pending = PlatformPendingPurchasesParams(false)
        `when`(factory.createBillingClient(context, callbackApi,
            PlatformBillingChoiceMode.PLAY_BILLING_ONLY, pending)).thenReturn(client)
        handler = MethodCallHandlerImpl(null, context, callbackApi, factory)
        handler.startConnection(1L, PlatformBillingChoiceMode.PLAY_BILLING_ONLY, pending) {}
        details = mock(QueryProductDetailsResult::class.java)
        `when`(details.productDetailsList).thenReturn(emptyList())
        `when`(details.unfetchedProductList).thenReturn(emptyList())
        doAnswer { invocation ->
            listeners.add(invocation.getArgument(1))
            null
        }.`when`(client).queryProductDetailsAsync(any(), any())
    }

    private fun query() {
        handler.queryProductDetailsAsync(products) { outcome ->
            // Mirrors a Pigeon message's one-reply contract.
            check(replies.isEmpty()) { "Reply already submitted" }
            replies.add(outcome)
        }
    }

    private fun deliver(index: Int = 0, code: Int = BillingClient.BillingResponseCode.OK) {
        listeners[index].onProductDetailsResponse(
            BillingResult.newBuilder().setResponseCode(code).build(), details)
    }

    @Test fun duplicateSuccessRepliesOnlyOnce() {
        query()
        deliver()
        deliver()
        assertEquals(1, replies.size)
        assertTrue(replies.single().isSuccess)
    }

    @Test fun errorThenLateSuccessPreservesTheFirstResponse() {
        query()
        deliver(code = BillingClient.BillingResponseCode.SERVICE_UNAVAILABLE)
        val first = replies.single().getOrThrow()
        deliver()
        assertSame(first, replies.single().getOrThrow())
        assertEquals(PlatformBillingResponse.SERVICE_UNAVAILABLE, first.billingResult.responseCode)
    }

    @Test fun synchronousFailureThenLateCallbackCannotReplyAgain() {
        doAnswer { invocation ->
            listeners.add(invocation.getArgument(1))
            throw IllegalStateException("Billing connection closed")
        }.`when`(client).queryProductDetailsAsync(any(), any())
        query()
        assertTrue(replies.single().isFailure)
        deliver()
        assertEquals(1, replies.size)
        assertTrue(replies.single().isFailure)
    }

    @Test fun independentQueriesEachReceiveOneResponse() {
        val first = mutableListOf<Result<PlatformProductDetailsResponse>>()
        val second = mutableListOf<Result<PlatformProductDetailsResponse>>()
        handler.queryProductDetailsAsync(products) { first.add(it) }
        handler.queryProductDetailsAsync(products) { second.add(it) }
        deliver(1)
        deliver(0)
        deliver(1)
        deliver(0)
        assertEquals(1, first.size)
        assertEquals(1, second.size)
        assertTrue(first.single().isSuccess)
        assertTrue(second.single().isSuccess)
    }
}
