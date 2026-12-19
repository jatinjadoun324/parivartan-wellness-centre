/** @type {import('tailwindcss').Config} */
module.exports = {
  content: ["./src/**/*.{ts,tsx}"],
  theme: {
    extend: {
      colors: {
        // PARIVARTAN brand palette (exact hex tokens finalized in docs/PRD.md OD-17)
        parivartan: {
          orange: "#D96B27",
          "orange-light": "#FDF1E8",
          forest: "#1E4D3B",
          "forest-light": "#EAF2EE",
          charcoal: "#1F2421",
          muted: "#5A625D",
          border: "#E3E6E2",
          surface: "#F8F7F4",
        },
      },
      fontFamily: {
        sans: ["var(--font-inter)", "system-ui", "sans-serif"],
      },
    },
  },
  plugins: [],
};
