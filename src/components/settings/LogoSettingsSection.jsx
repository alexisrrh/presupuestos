import { COMPANY_NAME, LOGO_HORIZONTAL } from '../../config/branding'

export default function LogoSettingsSection() {
  return (
    <section className="rounded-md border border-[#d8dfdb] bg-white p-5 shadow-sm sm:p-6">
      <h2 className="border-b border-[#e5e7eb] pb-4 text-lg font-semibold text-[#111827]">Logo oficial</h2>
      <div className="mt-5 flex flex-wrap items-center gap-5">
        <img src={LOGO_HORIZONTAL} alt={`Logo oficial de ${COMPANY_NAME}`} className="h-24 w-56 max-w-full rounded-md border border-[#e5e7eb] bg-white p-3 object-contain" />
        <p className="text-sm text-slate-600">Se usa en la plataforma y en los documentos que se generen a partir de ahora.</p>
      </div>
    </section>
  )
}
