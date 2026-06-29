//
//  ContentView.swift
//  CapitalistTestApp
//

import SwiftUI
import Capitalist

struct ContentView: View {
	@Environment(Capitalist.self) private var capitalist

	private var products: [CapitalistProduct] {
		capitalist.products.values.sorted { $0.id.rawValue < $1.id.rawValue }
	}

	var body: some View {
		NavigationStack {
			List {
				if !capitalist.hasLoadedProducts {
					HStack { ProgressView(); Text("Loading products…") }
				}
				ForEach(products) { product in
					ProductRow(product: product)
				}
			}
			.navigationTitle("Capitalist")
			.toolbar {
				Button("Restore") { Task { try? await capitalist.restore() } }
			}
		}
	}
}

struct ProductRow: View {
	@Environment(Capitalist.self) private var capitalist
	let product: CapitalistProduct

	private var isPurchased: Bool { capitalist.hasPurchased(product.id) }

	var body: some View {
		HStack {
			Text(SampleProducts.emoji(for: product.id))
				.font(.title)
			VStack(alignment: .leading) {
				Text(product.displayName ?? product.id.rawValue)
				if product.isSubscription {
					Text(String(describing: capitalist.status(of: product.id)))
						.font(.caption)
						.foregroundStyle(.secondary)
				}
			}
			Spacer()
			if isPurchased {
				Image(systemName: "checkmark.circle.fill")
					.foregroundStyle(.green)
			} else {
				Button(product.displayPrice ?? "Buy") {
					Task { try? await capitalist.purchase(product.id) }
				}
				.buttonStyle(.borderedProminent)
				.disabled(capitalist.phase.isBusy)
			}
		}
	}
}

#Preview {
	ContentView()
		.environment(Capitalist.shared)
}
