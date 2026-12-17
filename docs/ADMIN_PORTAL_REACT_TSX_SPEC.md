# MA E-Commerce: Admin Portal Specification (React 19 + TypeScript)
**Tech Stack**: React 19, TypeScript (TSX), Vite, Tailwind CSS, shadcn/ui, TanStack Query, TanStack Table, Recharts, Mapbox GL JS / Leaflet, Supabase Client SDK.

> [!NOTE]
> **Database Schema**: This document references the canonical schema defined in [`DATABASE_CANONICAL_SCHEMA.md`](DATABASE_CANONICAL_SCHEMA.md). All table definitions, columns, and constraints are authoritative only in that file.

---

## 1. Executive Overview & Architecture

The **MA E-Commerce Admin Portal** is an editorial-grade, enterprise web dashboard engineered for store managers, fulfillment coordinators, and dispatch operators. It communicates with:
1. **Supabase Auth**: Authenticates administrators with email/password or SSO; verifies `ROLE_ADMIN` claim.
2. **Spring Boot REST APIs**: Manages catalog, inventory, orders, customers, and analytics.
3. **Supabase Realtime**: Connects to the live fleet tracking channel to visualize active delivery couriers and orders on an interactive geospatial map.

```mermaid
flowchart TD
    subgraph Browser ["Admin Web Portal (React 19 + TSX)"]
        Router["React Router v6"]
        Query["TanStack Query (Cache & State)"]
        UI["shadcn/ui + Tailwind Design System"]
        FleetMap["Mapbox GL JS (Realtime Dispatch Map)"]
        AuthContext["Auth Context (Supabase JS)"]
    end

    subgraph SupabaseCloud ["Supabase Services"]
        Auth["Supabase Auth (Admin JWT)"]
        Storage["Supabase Storage (Product Images / Banners)"]
        RT["Supabase Realtime (Courier Telemetry WebSockets)"]
    end

    subgraph SpringBackend ["Spring Boot Core API"]
        AdminAPI["/api/v1/admin/* (Protected by ROLE_ADMIN)"]
    end

    AuthContext -->|Sign In / Verify Role| Auth
    Query -->|Axios Bearer JWT Request| AdminAPI
    FleetMap -->|Listen to courier:tracking:*| RT
    UI -->|Image Uploads (WebP)| Storage
```

---

## 2. Directory & Component Architecture

```
admin-portal/
├── public/
│   └── favicon.svg
├── src/
│   ├── api/
│   │   ├── client.ts             // Axios instance with Supabase Bearer token interceptor
│   │   ├── analytics.ts          // Revenue, Order KPI queries
│   │   ├── catalog.ts            // Product & Variant CRUD
│   │   ├── orders.ts             // Order fulfillment & courier assignment
│   │   └── fleet.ts              // Courier telemetry & active routes
│   ├── components/
│   │   ├── layout/
│   │   │   ├── AdminSidebar.tsx  // Glassmorphic collapsible navigation
│   │   │   ├── Header.tsx        // Admin profile, notifications, search
│   │   │   └── Breadcrumbs.tsx
│   │   ├── common/
│   │   │   ├── DataTable.tsx     // TanStack Table with pagination, sorting & filters
│   │   │   ├── StatusBadge.tsx   // Monochromatic luxury status pill
│   │   │   ├── ImageUpload.tsx   // Drag & drop upload directly to Supabase Storage
│   │   │   └── ConfirmDialog.tsx
│   │   ├── dashboard/
│   │   │   ├── StatCard.tsx      // KPI card with % trend comparison
│   │   │   ├── RevenueChart.tsx  // Recharts Area/Bar revenue analysis
│   │   │   └── RecentOrders.tsx
│   │   ├── map/
│   │   │   ├── FleetTrackingMap.tsx // Live Mapbox GL instance
│   │   │   ├── CourierMarker.tsx    // Custom animated car/bike pin with heading
│   │   │   └── OrderRouteLayer.tsx  // Destination & courier connecting polyline
│   │   └── ui/                   // Radix + shadcn/ui primitives (Button, Dialog, Dropdown)
│   ├── hooks/
│   │   ├── useAuth.ts            // Supabase auth state & role verification
│   │   ├── useRealtimeFleet.ts   // Supabase Realtime WebSocket listener for couriers
│   │   └── useDebounce.ts
│   ├── pages/
│   │   ├── DashboardPage.tsx     // Overview & metrics
│   │   ├── ProductsPage.tsx      // Product list & variant stock matrix
│   │   ├── ProductEditorPage.tsx // Create / Edit product with image uploads
│   │   ├── OrdersPage.tsx        // Orders table with state transitions
│   │   ├── DispatchMapPage.tsx   // Full-screen real-time delivery map
│   │   ├── CouriersPage.tsx      // Courier onboarding & active shifts
│   │   ├── CustomersPage.tsx     // Customer profiles & order histories
│   │   └── SettingsPage.tsx      // Store configuration & API keys
│   ├── types/
│   │   ├── product.ts
│   │   ├── order.ts
│   │   └── courier.ts
│   ├── App.tsx
│   └── main.tsx
```

---

## 3. Core Feature Specifications

### 3.1 Feature 1: Live Dispatch & Fleet Tracking Map (`DispatchMapPage.tsx`)
- **Geospatial View**: Uses Mapbox GL JS with a custom Dark/Monochrome luxury style.
- **Real-Time Fleet Visualization**:
  - Connects to Supabase Realtime channel `fleet:telemetry`.
  - Couriers appear as animated directional pins indicating their vehicle type (Scooter/Van), speed, and heading angle (`bearing`).
  - Tapping a courier marker opens a drawer showing: Current delivery, battery level, active speed, destination address, and dynamic ETA.
- **One-Click Courier Assignment**:
  - When an order enters `PAID` or `PROCESSING`, the admin sees unassigned orders highlighted on the map.
  - Clicking "Assign" allows picking the closest available courier computed via PostGIS distance.

```tsx
// src/components/map/FleetTrackingMap.tsx
import React, { useEffect, useRef, useState } from 'react';
import mapboxgl from 'mapbox-gl';
import { supabase } from '../../lib/supabase';
import { CourierTelemetry } from '../../types/courier';

mapboxgl.accessToken = import.meta.env.VITE_MAPBOX_TOKEN;

export const FleetTrackingMap: React.FC = () => {
  const mapContainer = useRef<HTMLDivElement>(null);
  const map = useRef<mapboxgl.Map | null>(null);
  const markersRef = useRef<{ [key: string]: mapboxgl.Marker }>({});
  const [activeCouriers, setActiveCouriers] = useState<{ [id: string]: CourierTelemetry }>({});

  useEffect(() => {
    if (!mapContainer.current) return;

    map.current = new mapboxgl.Map({
      container: mapContainer.current,
      style: 'mapbox://styles/mapbox/dark-v11', // Luxury dark theme
      center: [104.9282, 11.5564], // Phnom Penh / Default hub
      zoom: 12,
    });

    map.current.addControl(new mapboxgl.NavigationControl(), 'top-right');

    // Subscribe to Supabase Realtime Broadcast Channel
    const channel = supabase.channel('fleet:telemetry')
      .on('broadcast', { event: 'location_update' }, ({ payload }) => {
        const update = payload as CourierTelemetry;
        setActiveCouriers((prev) => ({ ...prev, [update.courierId]: update }));
        updateCourierMarker(update);
      })
      .subscribe();

    return () => {
      supabase.removeChannel(channel);
      map.current?.remove();
    };
  }, []);

  const updateCourierMarker = (courier: CourierTelemetry) => {
    if (!map.current) return;

    let marker = markersRef.current[courier.courierId];
    if (!marker) {
      // Create custom DOM element for vehicle pin
      const el = document.createElement('div');
      el.className = 'w-9 h-9 bg-black border-2 border-white rounded-full flex items-center justify-center shadow-2xl transition-transform duration-500';
      el.innerHTML = `<svg class="w-5 h-5 text-white" fill="none" stroke="currentColor" viewBox="0 0 24 24"><path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M13 10V3L4 14h7v7l9-11h-7z"/></svg>`;

      marker = new mapboxgl.Marker(el)
        .setLngLat([courier.longitude, courier.latitude])
        .addTo(map.current);
      markersRef.current[courier.courierId] = marker;
    } else {
      // Animate coordinate transition & rotate bearing
      marker.setLngLat([courier.longitude, courier.latitude]);
      const el = marker.getElement();
      el.style.transform += ` rotate(${courier.bearing}deg)`;
    }
  };

  return (
    <div className="relative w-full h-[calc(100vh-64px)]">
      <div ref={mapContainer} className="w-full h-full" />
      <div className="absolute top-4 left-4 bg-white/90 backdrop-blur-md p-4 rounded-xl shadow-lg border border-neutral-200">
        <h3 className="font-semibold text-neutral-900">Active Fleet</h3>
        <p className="text-sm text-neutral-500">{Object.keys(activeCouriers).length} Couriers Online</p>
      </div>
    </div>
  );
};
```

---

### 3.2 Feature 2: Product & Multi-Variant Stock Matrix (`ProductsPage.tsx`)
- High-fashion apparel requires strict variant modeling: Color, Hex Code, Size, SKU, and Stock Quantity.
- **Visual Matrix**:
  - Displays color swatches matching the Flutter app's `ProductColor`.
  - Real-time stock decrement alerts (< 5 units highlighted in red with badge "Low Stock").
  - Quick inline stock editor: Click any variant's stock number to edit directly without navigating to another page.

```tsx
// src/components/products/VariantStockMatrix.tsx
import React from 'react';
import { ProductVariant } from '../../types/product';
import { Input } from '../ui/input';

interface Props {
  variants: ProductVariant[];
  onStockChange: (variantId: string, newStock: number) => void;
}

export const VariantStockMatrix: React.FC<Props> = ({ variants, onStockChange }) => {
  return (
    <div className="border border-neutral-200 rounded-xl overflow-hidden bg-white">
      <table className="w-full text-left text-sm">
        <thead className="bg-neutral-50 border-b border-neutral-200 text-neutral-600 font-medium">
          <tr>
            <th className="py-3 px-4">Color</th>
            <th className="py-3 px-4">Size</th>
            <th className="py-3 px-4">SKU</th>
            <th className="py-3 px-4">Stock Available</th>
            <th className="py-3 px-4">Status</th>
          </tr>
        </thead>
        <tbody className="divide-y divide-neutral-100">
          {variants.map((v) => (
            <tr key={v.id} className="hover:bg-neutral-50/50">
              <td className="py-3 px-4 flex items-center gap-2">
                <span className="w-4 h-4 rounded-full border border-neutral-300" style={{ backgroundColor: v.colorHex }} />
                <span>{v.colorName}</span>
              </td>
              <td className="py-3 px-4 font-mono font-medium">{v.size}</td>
              <td className="py-3 px-4 text-neutral-500 font-mono text-xs">{v.sku}</td>
              <td className="py-3 px-4 w-32">
                <Input
                  type="number"
                  min="0"
                  defaultValue={v.stockQuantity}
                  onChange={(e) => onStockChange(v.id, parseInt(e.target.value) || 0)}
                  className="h-8 font-mono"
                />
              </td>
              <td className="py-3 px-4">
                {v.stockQuantity <= 0 ? (
                  <span className="inline-flex px-2 py-0.5 rounded text-xs font-medium bg-red-100 text-red-700">Out of Stock</span>
                ) : v.stockQuantity < 5 ? (
                  <span className="inline-flex px-2 py-0.5 rounded text-xs font-medium bg-amber-100 text-amber-700">Low Stock ({v.stockQuantity})</span>
                ) : (
                  <span className="inline-flex px-2 py-0.5 rounded text-xs font-medium bg-emerald-100 text-emerald-700">In Stock</span>
                )}
              </td>
            </tr>
          ))}
        </tbody>
      </table>
    </div>
  );
};
```

---

### 3.3 Feature 3: Order State Transition Pipeline (`OrdersPage.tsx`)
- Enforces the strict Order State Machine with visual action buttons:
  - `PAYMENT_PENDING` -> Verify or Cancel
  - `PAID` -> Click `Mark as Processing` (Warehouse staff packaging)
  - `PROCESSING` -> Click `Assign Courier` (Transitions to `DISPATCHED` & activates live map tracking)
  - `DISPATCHED` -> Live Courier Tracker link appears
  - `DELIVERED` -> Archived into Completed Orders

---

## 4. Supabase Authenticated API Client (`src/api/client.ts`)

```typescript
import axios from 'axios';
import { supabase } from '../lib/supabase';

export const apiClient = axios.create({
  baseURL: import.meta.env.VITE_API_BASE_URL || 'http://localhost:8080/api/v1',
  headers: {
    'Content-Type': 'application/json',
  },
});

// Attach Supabase JWT to every request sent to Spring Boot
apiClient.interceptors.request.use(async (config) => {
  const { data: { session } } = await supabase.auth.getSession();
  if (session?.access_token) {
    config.headers.Authorization = `Bearer ${session.access_token}`;
  }
  return config;
});

// Global Error Handler (401 Unauthorized / 403 Forbidden)
apiClient.interceptors.response.use(
  (response) => response,
  (error) => {
    if (error.response?.status === 401) {
      supabase.auth.signOut();
      window.location.href = '/login';
    }
    return Promise.reject(error);
  }
);
```

---

## 5. Security & Role Guards (`src/components/layout/AdminRouteGuard.tsx`)

```tsx
import React, { useEffect, useState } from 'react';
import { Navigate, Outlet } from 'react-router-dom';
import { supabase } from '../../lib/supabase';

export const AdminRouteGuard: React.FC = () => {
  const [loading, setLoading] = useState(true);
  const [isAdmin, setIsAdmin] = useState(false);

  useEffect(() => {
    const checkRole = async () => {
      const { data: { user } } = await supabase.auth.getUser();
      if (!user) {
        setIsAdmin(false);
      } else {
        const role = user.user_metadata?.role || user.app_metadata?.role;
        setIsAdmin(role === 'ADMIN' || role === 'ROLE_ADMIN');
      }
      setLoading(false);
    };

    checkRole();
  }, []);

  if (loading) {
    return (
      <div className="h-screen w-screen flex items-center justify-center bg-neutral-950 text-white">
        <div className="animate-spin rounded-full h-8 w-8 border-b-2 border-white" />
      </div>
    );
  }

  return isAdmin ? <Outlet /> : <Navigate to="/unauthorized" replace />;
};
```
