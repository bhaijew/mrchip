export interface PresetFoodImage {
  id: string;
  label: string;
  group: "Pizzas" | "Burgers" | "Sides" | "Drinks" | "Deals";
  url: string;
}

export const PRESET_FOOD_IMAGES: PresetFoodImage[] = [
  { id: "tikka", label: "Chicken Tikka Pizza", group: "Pizzas", url: "/menu-presets/tikka-pizza.jpg" },
  { id: "fajita", label: "Chicken Fajita Pizza", group: "Pizzas", url: "/menu-presets/fajita-pizza.jpg" },
  { id: "pepperoni", label: "Pepperoni Pizza", group: "Pizzas", url: "/menu-presets/pepperoni-pizza.jpg" },
  { id: "crown", label: "Crown Crust Pizza", group: "Pizzas", url: "/menu-presets/crown-crust-pizza.jpg" },
  { id: "malai", label: "Malai Boti Pizza", group: "Pizzas", url: "/menu-presets/malai-boti-pizza.jpg" },
  { id: "cheese", label: "Cheese Margherita", group: "Pizzas", url: "/menu-presets/cheese-pizza.jpg" },
  { id: "zinger", label: "Zinger Burger", group: "Burgers", url: "/menu-presets/zinger-burger.jpg" },
  { id: "beef", label: "Double Beef Burger", group: "Burgers", url: "/menu-presets/beef-burger.jpg" },
  { id: "sides", label: "Garlic Bread & Fries", group: "Sides", url: "/menu-presets/sides-garlic-fries.jpg" },
  { id: "pepsi", label: "Cold Drink / Cola", group: "Drinks", url: "/menu-presets/cold-drink.jpg" },
  { id: "water", label: "Mineral Water", group: "Drinks", url: "/menu-presets/mineral-water.jpg" },
  { id: "deal", label: "Pizza Combo Deal", group: "Deals", url: "/menu-presets/family-deal.jpg" },
];
