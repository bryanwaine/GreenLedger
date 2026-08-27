import styles from "./page.module.css";

const foundations = [
  {
    title: "Application shell",
    detail: "Next.js App Router with Server Components as the default.",
  },
  {
    title: "Physical data model",
    detail: "A reviewed Prisma schema designed for tenant-safe PostgreSQL.",
  },
  {
    title: "Quality gates",
    detail:
      "Strict types, tests, accessibility checks, and reproducible builds.",
  },
] as const;

export default function Home() {
  return (
    <div className={styles.page}>
      <header className={styles.header}>
        <span className={styles.mark} aria-hidden="true">
          GL
        </span>
        <span className={styles.brand}>GreenLedger</span>
        <span className={styles.badge}>Foundation milestone</span>
      </header>

      <main id="main-content" className={styles.main}>
        <p className={styles.eyebrow}>Energy data you can account for</p>
        <h1>Carbon reporting built on auditable evidence.</h1>
        <p className={styles.intro}>
          GreenLedger is being built to turn supplier energy records into
          reproducible UK carbon reports, without hiding source values or
          calculation decisions.
        </p>

        <section
          className={styles.foundation}
          aria-labelledby="foundation-title"
        >
          <div className={styles.sectionHeading}>
            <p>Milestone M0</p>
            <h2 id="foundation-title">
              The engineering foundation is in place.
            </h2>
          </div>
          <ul className={styles.cards}>
            {foundations.map((foundation, index) => (
              <li key={foundation.title} className={styles.card}>
                <span aria-hidden="true">0{index + 1}</span>
                <h3>{foundation.title}</h3>
                <p>{foundation.detail}</p>
              </li>
            ))}
          </ul>
        </section>
      </main>

      <footer className={styles.footer}>
        <span>Open-source portfolio project</span>
        <span>Synthetic data only</span>
      </footer>
    </div>
  );
}
